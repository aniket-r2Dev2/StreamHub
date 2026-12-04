import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { displayText, filterPlatforms, officialURL, validateCatalogue } from "../src/catalogue.mjs";
const fixture = JSON.parse(await readFile(new URL("../../StreamHub/platforms.json", import.meta.url)));
const platforms = validateCatalogue(fixture);
test("shared native catalogue is valid and stable", () => {
  assert.equal(platforms.length, fixture.platforms.length);
  assert.deepEqual(platforms.map((p) => p.id), fixture.platforms.map((p) => p.id.toLowerCase()));
});
test("only public HTTPS provider links are accepted", () => {
  assert.equal(officialURL("https://www.netflix.com"), "https://www.netflix.com/");
  for (const value of ["http://example.com", "javascript:alert(1)", "https://user:password@example.com",
    "https://127.0.0.1", "https://foo.local", "https://example.com:444", "https://example.com?token=1",
    "https://example.com#fragment", "https://example.com\\@evil.com", "https://localhost"]) {
    assert.equal(officialURL(value), null, value);
  }
});
test("rejects duplicate identifiers, unsupported schema, categories and URLs", () => {
  for (const change of [
    (data) => { data.schemaVersion = 99; },
    (data) => { data.platforms[1].id = data.platforms[0].id.toUpperCase(); },
    (data) => { data.platforms[0].url = "javascript:alert(1)"; },
    (data) => { data.platforms[0].regions = ["*", "IN"]; },
    (data) => { data.platforms[0].categories = ["unknown"]; },
    (data) => { data.platforms[0].pricing = "unknown"; }
  ]) {
    const copy = structuredClone(fixture); change(copy);
    assert.throws(() => validateCatalogue(copy), /Invalid catalogue/);
  }
});
test("filters name, hostname, category, region and favorites", () => {
  const netflix = platforms.find((p) => p.name === "Netflix");
  assert.deepEqual(filterPlatforms(platforms, { query: "NETFLIX movies" }).map((p) => p.name), ["Netflix"]);
  assert.deepEqual(filterPlatforms(platforms, { query: "tv.apple.com" }).map((p) => p.name), ["Apple TV"]);
  assert.ok(filterPlatforms(platforms, { category: "Sports", region: "IN" }).every((p) => p.categories.includes("Sports")));
  assert.ok(filterPlatforms(platforms, { region: "US" }).every((p) => p.regions.includes("*")));
  assert.deepEqual(filterPlatforms(platforms, { favoritesOnly: true, favorites: new Set([netflix.id]) }), [netflix]);
  assert.equal(filterPlatforms(platforms, { query: "no such platform" }).length, 0);
});
test("presentation normalizes forbidden punctuation without mutating data", () => {
  const original = "Name\u2014Title";
  assert.equal(displayText(original), "Name - Title");
  assert.equal(original, "Name\u2014Title");
});
