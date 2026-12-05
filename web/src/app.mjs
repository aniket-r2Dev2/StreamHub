import { displayText, filterPlatforms, validateCatalogue } from "./catalogue.mjs";
import { openFavorites, readFavorites, setFavorite } from "./storage.mjs";
const $ = (id) => document.getElementById(id);
const els = Object.fromEntries(["directory", "privacy", "page-title", "page-description", "search", "category", "region",
  "storage-status", "catalogue-error", "results-title", "count", "platforms", "empty"].map((id) => [id, $(id)]));
let platforms = [], favorites = new Set(), db = null, loaded = false, route = "home", saving = false;
function notice(id, message) {
  els[id].textContent = message;
  els[id].hidden = !message;
}
function option(value, label) {
  const node = document.createElement("option");
  node.value = value; node.textContent = label; return node;
}
function textNode(tag, content, className) {
  const node = document.createElement(tag);
  node.textContent = displayText(content);
  if (className) node.className = className;
  return node;
}
function render(focusId = null) {
  if (!loaded) return;
  const items = filterPlatforms(platforms, {
    query: els.search.value, category: els.category.value, region: els.region.value,
    favoritesOnly: route === "favorites", favorites
  });
  els.count.textContent = items.length + (items.length === 1 ? " platform" : " platforms");
  els.empty.hidden = items.length > 0;
  els.empty.textContent = route === "favorites" && favorites.size === 0
    ? "No favorites yet. Save a platform from Home." : "No matching platforms. Try another search or filter.";
  const fragment = document.createDocumentFragment();
  for (const entry of items) {
    const card = document.createElement("article");
    card.className = "platform-card";
    const top = document.createElement("div"); top.className = "card-top";
    const glyph = textNode("span", [...entry.name][0].toUpperCase(), "glyph");
    glyph.setAttribute("aria-hidden", "true");
    const favorite = document.createElement("button");
    favorite.type = "button"; favorite.className = "favorite"; favorite.dataset.id = entry.id;
    const selected = favorites.has(entry.id);
    favorite.textContent = selected ? "★" : "☆";
    favorite.setAttribute("aria-label", displayText("Favorite " + entry.name));
    favorite.setAttribute("aria-pressed", String(selected));
    favorite.disabled = !db || saving;
    favorite.addEventListener("click", () => toggle(entry.id));
    top.append(glyph, favorite);
    const label = textNode("h3", entry.name);
    const pricing = { subscription: "Subscription", mixed: "Mixed access", free: "Free access listed" }[entry.pricing];
    const meta = textNode("p", entry.categories.join(" · ") + " · " + pricing, "metadata");
    const link = textNode("a", "Open website", "open-link");
    link.href = entry.url; link.target = "_blank"; link.rel = "noopener noreferrer";
    link.setAttribute("aria-label", displayText("Open " + entry.name + " website in new tab"));
    card.append(top, label, meta, link);
    fragment.append(card);
  }
  els.platforms.replaceChildren(fragment);
  if (focusId) {
    const button = [...els.platforms.querySelectorAll("button")].find((node) => node.dataset.id === focusId);
    if (button && !button.disabled) button.focus();
    else els.search.focus();
  }
}
async function toggle(id) {
  if (!db || saving) return;
  saving = true;
  for (const button of els.platforms.querySelectorAll("button")) button.disabled = true;
  try {
    await setFavorite(db, id, !favorites.has(id));
    favorites = await readFavorites(db);
    notice("storage-status", "");
  } catch {
    notice("storage-status", "Favorites could not be saved. Reload to check your stored favorites.");
  } finally { saving = false; render(id); }
}
function navigate() {
  const hash = location.hash.slice(1);
  route = ["favorites", "privacy"].includes(hash) ? hash : "home";
  for (const link of document.querySelectorAll("[data-route]")) {
    if (link.dataset.route === route) link.setAttribute("aria-current", "page");
    else link.removeAttribute("aria-current");
  }
  els.directory.hidden = route === "privacy";
  els.privacy.hidden = route !== "privacy";
  els["page-title"].textContent = route === "favorites" ? "Your favorites." : "Your entertainment.";
  els["page-description"].textContent = route === "favorites" ? "Your saved streaming platforms on this device." : "Explore official streaming platforms and keep your favorites close.";
  els["results-title"].textContent = route === "favorites" ? "Saved platforms" : "Platforms";
  document.title = route === "privacy" ? "Watchvane | Privacy" : route === "favorites" ? "Watchvane | Favorites" : "Watchvane | Your entertainment";
  render();
}
async function init() {
  navigate();
  window.addEventListener("hashchange", navigate);
  for (const element of [els.search, els.category, els.region]) element.addEventListener(element === els.search ? "input" : "change", () => render());
  const [catalogue, storage] = await Promise.allSettled([
    (async () => {
      const response = await fetch("./catalogue.json", { credentials: "omit", redirect: "error" });
      if (!response.ok) throw new Error("Catalogue unavailable");
      const data = await response.text();
      if (new TextEncoder().encode(data).length > 128 * 1024) throw new Error("Catalogue too large");
      return validateCatalogue(JSON.parse(data));
    })(),
    (async () => {
      const database = await openFavorites();
      try { return { database, saved: await readFavorites(database) }; }
      catch (error) { database.close(); throw error; }
    })()
  ]);
  if (storage.status === "fulfilled") { db = storage.value.database; favorites = storage.value.saved; }
  else notice("storage-status", "Local favorites are unavailable in this browser. You can still browse platforms.");
  if (catalogue.status !== "fulfilled") {
    notice("catalogue-error", "The platform catalogue could not be loaded. Reload to try again.");
    els.count.textContent = "Catalogue unavailable";
    return;
  }
  platforms = catalogue.value;
  const categories = [...new Set(platforms.flatMap((entry) => entry.categories))].sort();
  const regions = [...new Set(platforms.flatMap((entry) => entry.regions).filter((value) => value !== "*"))].sort();
  const names = new Intl.DisplayNames(["en"], { type: "region" });
  for (const category of categories) els.category.append(option(category, displayText(category)));
  for (const region of regions) els.region.append(option(region, displayText(names.of(region) ?? region)));
  loaded = true;
  render();
  // Keep the connection valid when a page is restored from the back/forward cache.
  // Browser teardown releases it; a version change closes it in openFavorites.
}
init().catch(() => {
  notice("catalogue-error", "Watchvane could not start. Reload to try again.");
  els.count.textContent = "Unavailable";
});
