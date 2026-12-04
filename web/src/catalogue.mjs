export const CATEGORIES = ["Movies & TV", "Sports", "Live", "Anime", "Documentaries"];
const reserved = [".local", ".localhost", ".internal", ".test", ".invalid", ".example", ".onion"];
export const displayText = (value) => value.replace(/[ \t]*\u2014[ \t]*/g, " - ");
export function officialURL(value) {
  if (typeof value !== "string" || /[\s\\]/u.test(value) || !value.startsWith("https://")) return null;
  try {
    const url = new URL(value);
    const host = url.hostname.toLowerCase();
    if (url.protocol !== "https:" || url.username || url.password || url.port ||
        url.search || url.hash || value.includes("?") || value.includes("#") ||
        host.length > 253 || reserved.some((suffix) => host.endsWith(suffix)) ||
        !/^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$/.test(host)) return null;
    return url.href;
  } catch { return null; }
}
const boundedText = (value, limit) => typeof value === "string" && value.trim().length > 0 &&
  value.length <= limit && !/[\u0000-\u001f\u007f]/u.test(value);
const uniqueArray = (value, maximum, predicate) => Array.isArray(value) && value.length > 0 &&
  value.length <= maximum && new Set(value).size === value.length && value.every(predicate);
export function validateCatalogue(data) {
  if (data?.schemaVersion !== 1 || !Number.isSafeInteger(data.revision) || data.revision < 1 ||
      !Array.isArray(data.platforms) || data.platforms.length < 1 || data.platforms.length > 100) throw new Error("Invalid catalogue");
  const ids = new Set();
  return data.platforms.map((entry) => {
    if (!entry || typeof entry.id !== "string" ||
        !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(entry.id) ||
        ids.has(entry.id.toLowerCase()) || !boundedText(entry.name, 80) ||
        !boundedText(entry.icon, 80) || !officialURL(entry.url) ||
        !uniqueArray(entry.regions, 250, (value) => typeof value === "string" && /^(?:\*|[A-Z]{2})$/.test(value)) ||
        (entry.regions.includes("*") && entry.regions.length !== 1) ||
        !uniqueArray(entry.categories, CATEGORIES.length, (value) => CATEGORIES.includes(value)) ||
        !["free", "mixed", "subscription"].includes(entry.pricing) || !["embedded", "browser"].includes(entry.playbackMode)) {
      throw new Error("Invalid catalogue entry");
    }
    const id = entry.id.toLowerCase();
    ids.add(id);
    return { id, name: entry.name, url: officialURL(entry.url), regions: [...entry.regions],
      categories: [...entry.categories], pricing: entry.pricing };
  });
}
export function filterPlatforms(platforms, { query = "", category = "", region = "", favoritesOnly = false, favorites = new Set() } = {}) {
  const terms = query.trim().toLowerCase().split(/\s+/).filter(Boolean);
  return platforms.filter((entry) => {
    const searchable = [entry.name, new URL(entry.url).hostname, ...entry.categories, entry.pricing].join(" ").toLowerCase();
    return (!favoritesOnly || favorites.has(entry.id)) && (!category || entry.categories.includes(category)) &&
      (!region || entry.regions.includes("*") || entry.regions.includes(region)) && terms.every((term) => searchable.includes(term));
  });
}
