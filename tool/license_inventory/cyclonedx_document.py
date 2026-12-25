# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
"""Convert the collected SBOM into a CycloneDX 1.6 JSON document.

Used by generate_sbom.py. The input is what was collected plus the finished
SPDX document, which holds the relationships, the built files, the commit date
and the licence notices, so the two documents cannot disagree. Standard library
only and deterministic.

No component is nested, because scanners such as Trivy read only the top level.
The property "raumfreund:sbom:commit" of the metadata is the full commit, with
"-dirty" for a modified checkout.

Every SPDX relationship has one place here; anything else is an error:

- DESCRIBES: the app is metadata.component, built files are components.
- DEPENDS_ON: the dependencies graph. An element has an entry only if its
  dependencies are known: it has such a relationship, or its graph is resolved
  completely (then the list may be empty). No entry means unknown.
- CONTAINS: the property "raumfreund:sbom:contained-in" of the contained
  component holds the bom-ref of its one container.
- GENERATED_FROM: pedigree.ancestors of the generated component. An ancestor
  is a copy without a bom-ref, because a bom-ref names one element. An element
  with no other role (a source that does not ship) exists only there.
  Otherwise the copy's property "raumfreund:sbom:ref" holds the bom-ref of the
  original.

The bom-ref of an element is its SPDX identifier.
"""

from __future__ import annotations

import re
import uuid
from collections.abc import Iterable, Iterator, Sequence
from collections.abc import Set as AbstractSet
from typing import Any, Protocol

DOCUMENT = "SPDXRef-DOCUMENT"
REF_PROPERTY = "raumfreund:sbom:ref"
CONTAINED_PROPERTY = "raumfreund:sbom:contained-in"
COMMIT_PROPERTY = "raumfreund:sbom:commit"
NOTICE_PROPERTY = "raumfreund:sbom:licence-notice:"
TYPES = {
    "APPLICATION": "application",
    "FILE": "file",
    "FRAMEWORK": "framework",
    "LIBRARY": "library",
}
HASHES = {"SHA1": "SHA-1", "SHA256": "SHA-256"}
# One identifier from the SPDX licence list; anything longer is an expression.
_LICENSE_ID = re.compile(r"(?!LicenseRef-|DocumentRef-)[A-Za-z0-9.-]+")


class CycloneDxError(Exception):
    """The input cannot be represented completely and consistently."""


class Component(Protocol):
    """What is read from a generate_sbom.Component."""

    @property
    def spdx_id(self) -> str: ...
    @property
    def name(self) -> str: ...
    @property
    def group(self) -> str: ...
    @property
    def version(self) -> str: ...
    @property
    def license(self) -> str: ...
    @property
    def download(self) -> str: ...
    @property
    def purl(self) -> str: ...
    @property
    def checksums(self) -> tuple[tuple[str, str], ...]: ...
    @property
    def comment(self) -> str: ...
    @property
    def purpose(self) -> str: ...


class Collected(Protocol):
    """What is read from generate_sbom.Sbom."""

    @property
    def components(self) -> Sequence[Component]: ...
    @property
    def app(self) -> str: ...
    @property
    def commit(self) -> str: ...
    @property
    def resolved(self) -> AbstractSet[str]:
        """Identifiers whose dependencies are completely known."""


def licenses_json(expression: str) -> list[dict[str, Any]]:
    """Return the CycloneDX licence choice of an SPDX licence expression."""
    if _LICENSE_ID.fullmatch(expression):
        return [{"license": {"id": expression}}]
    return [{"expression": expression}]


def hashes_json(checksums: Iterable[tuple[str, str]]) -> list[dict[str, str]]:
    """Return the CycloneDX form of ``(algorithm, digest)`` pairs."""
    return [{"alg": HASHES[name], "content": value} for name, value in checksums]


def component_json(component: Component, notices: dict[str, str]) -> dict[str, Any]:
    """Return the CycloneDX component; ``notices`` explain LicenseRef names."""
    if component.purpose not in TYPES:
        raise CycloneDxError(f"{component.spdx_id}: unknown purpose {component.purpose}")
    result: dict[str, Any] = {
        "type": TYPES[component.purpose],
        "bom-ref": component.spdx_id,
        "name": component.name.removeprefix(f"{component.group}:"),
        "licenses": licenses_json(component.license),
    }
    if component.group:
        result["group"] = component.group
    if component.version:
        result["version"] = component.version
    if component.comment:
        result["description"] = component.comment
    if component.checksums:
        result["hashes"] = hashes_json(component.checksums)
    if component.purl:
        result["purl"] = component.purl
    if component.download != "NOASSERTION":
        kind = "vcs" if component.download.startswith("git+") else "distribution"
        if component.purpose == "FILE" and kind == "distribution":
            kind = "website"  # the page of a recording, not a download
        result["externalReferences"] = [{"type": kind, "url": component.download}]
    if properties := [
        {"name": NOTICE_PROPERTY + name, "value": text}
        for name, text in sorted(notices.items())
        if name in component.license.split()
    ]:
        result["properties"] = properties
    return result


def file_json(file: dict[str, Any]) -> dict[str, Any]:
    """Return the component of an entry of the SPDX ``files`` list."""
    return {
        "type": "file",
        "bom-ref": file["SPDXID"],
        "name": file["fileName"].removeprefix("./"),
        "hashes": hashes_json((c["algorithm"], c["checksumValue"]) for c in file["checksums"]),
    }


def ancestor_json(origin: dict[str, Any]) -> dict[str, Any]:
    """Return a copy of a component without its identity and own pedigree."""
    return {key: value for key, value in origin.items() if key not in ("bom-ref", "pedigree")}


def add_property(element: dict[str, Any], name: str, value: str) -> None:
    """Append a property; the list is replaced, as copies may share it."""
    element["properties"] = [*element.get("properties", []), {"name": name, "value": value}]


def relate(
    elements: dict[str, dict[str, Any]],
    relationships: Sequence[dict[str, str]],
    app: str,
    resolved: Iterable[str],
) -> tuple[dict[str, list[str]], set[str]]:
    """Place every relationship into ``elements``.

    Return the DEPENDS_ON graph and the elements that are only origins.
    """
    graph: dict[str, list[str]] = {ref: [] for ref in resolved}
    parents: dict[str, str] = {}
    origins: list[tuple[str, str]] = []
    for relationship in relationships:
        source = relationship["spdxElementId"]
        kind = relationship["relationshipType"]
        target = relationship["relatedSpdxElement"]
        described = kind == "DESCRIBES" and source == DOCUMENT
        if target not in elements or (source not in elements and not described):
            raise CycloneDxError(f"relationship to an unknown element: {source} {kind} {target}")
        if described:
            if target != app and elements[target]["type"] != "file":
                raise CycloneDxError(f"described element is neither app nor file: {target}")
        elif kind == "DEPENDS_ON":
            graph.setdefault(source, []).append(target)
        elif kind == "CONTAINS":
            if target == app or parents.setdefault(target, source) != source:
                raise CycloneDxError(f"{target} cannot be contained in {source} too")
        elif kind == "GENERATED_FROM":
            origins.append((source, target))
        else:
            raise CycloneDxError(f"unsupported relationship type {kind}")
    other_roles = {app, *graph, *parents, *parents.values(), *(source for source, _ in origins)}
    other_roles.update(*graph.values())
    only_origins = {target for _, target in origins} - other_roles
    # Copies first: an ancestor does not say where its original is contained.
    for source, target in origins:
        ancestor = ancestor_json(elements[target])
        if target not in only_origins:
            add_property(ancestor, REF_PROPERTY, target)
        pedigree = elements[source].setdefault("pedigree", {"ancestors": []})
        pedigree["ancestors"].append(ancestor)
    for child, parent in parents.items():
        add_property(elements[child], CONTAINED_PROPERTY, parent)
    return graph, only_origins


def walk(components: Iterable[dict[str, Any]]) -> Iterator[dict[str, Any]]:
    """Yield components with all their pedigree components."""
    for component in components:
        yield component
        yield from walk(component.get("pedigree", {}).get("ancestors", []))


def check_references(document: dict[str, Any], expected: set[str]) -> None:
    """Fail on repeated, missing or dangling references; no schema checks these."""
    everything = list(walk([document["metadata"]["component"], *document["components"]]))
    refs = [component["bom-ref"] for component in everything if "bom-ref" in component]
    if repeated := sorted({ref for ref in refs if refs.count(ref) > 1}):
        raise CycloneDxError(f"bom-ref used twice: {repeated}")
    if lost := sorted(expected - set(refs)):
        raise CycloneDxError(f"components missing in the document: {lost}")
    used = {entry["ref"] for entry in document["dependencies"]}
    used |= {ref for entry in document["dependencies"] for ref in entry["dependsOn"]}
    used |= {
        item["value"]
        for component in everything
        for item in component.get("properties", [])
        if item["name"] in (REF_PROPERTY, CONTAINED_PROPERTY)
    }
    if dangling := sorted(used - set(refs)):
        raise CycloneDxError(f"references to unknown elements: {dangling}")


def build_document(sbom: Collected, spdx: dict[str, Any], tool: tuple[str, str]) -> dict[str, Any]:
    """Return the CycloneDX document.

    ``spdx`` is the SPDX document of the same run and ``tool`` the generator's
    name and version.
    """
    app = sbom.app
    notices = {
        entry["licenseId"]: entry["extractedText"] for entry in spdx["hasExtractedLicensingInfos"]
    }
    elements: dict[str, dict[str, Any]] = {}
    files = [file_json(file) for file in spdx.get("files", [])]
    for element in [*(component_json(c, notices) for c in sbom.components), *files]:
        if elements.setdefault(element["bom-ref"], element) is not element:
            raise CycloneDxError(f"bom-ref used twice: {element['bom-ref']}")
    if app not in elements:
        raise CycloneDxError(f"application {app} is not a component")
    # The only supplier named is the app's, and never with an address.
    owner = next(p["supplier"] for p in spdx["packages"] if p["SPDXID"] == app)
    elements[app]["supplier"] = {"name": owner.removeprefix("Person: ")}
    graph, only_origins = relate(elements, spdx["relationships"], app, sbom.resolved)
    serial = uuid.uuid5(uuid.NAMESPACE_URL, spdx["documentNamespace"])
    document = {
        "$schema": "http://cyclonedx.org/schema/bom-1.6.schema.json",
        "bomFormat": "CycloneDX",
        "specVersion": "1.6",
        "serialNumber": f"urn:uuid:{serial}",
        "version": 1,
        "metadata": {
            "timestamp": spdx["creationInfo"]["created"],
            "tools": {"components": [{"type": "application", "name": tool[0], "version": tool[1]}]},
            "component": elements[app],
            "properties": [{"name": COMMIT_PROPERTY, "value": sbom.commit}],
        },
        "components": [
            element
            for ref, element in sorted(elements.items())
            if ref != app and ref not in only_origins
        ],
        "dependencies": [
            {"ref": ref, "dependsOn": sorted(targets)} for ref, targets in sorted(graph.items())
        ],
    }
    check_references(document, set(elements) - only_origins)
    return document
