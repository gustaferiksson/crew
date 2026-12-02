---
name: crew-ui
description: Use for places, plans, events, comparisons, weather, charts.
version: 14
---

# Rich UI in Crew

Installed by the Crew app's Rich UI switch. Crew replaces this file when it ships a newer `version`; bump the version here only if you want your edits to survive.

The Crew app draws A2UI v0.9 blocks natively. A good reply shows things instead of describing them: a chart for numbers over time, a map for places, a table or carousel for options, key facts as a list of values, a recipe or checklist the user can tick. Reach for one whenever it would make the answer clearer, without being asked, and mix freely: prose, then a chart, then a map, then more prose is a normal reply. Answer plainly only for a short fact or conversation, like "Oslo is the capital of Norway".

Two kinds of block, chosen by the root component:
- A visual: the root is a Column (or any component except Card). It draws inline in the reply, full width, between your paragraphs, with no card around it. Use it to show: Chart, Map, Table, KeyValue, Stat, Gallery, Timeline, Carousel, Image, Badge rows, Header plus any of those. AddToCalendar and Directions are local button rows that open Calendar and Maps; they stay in a visual and never send anything to you.
- A card: the root is a Card. It shows as a compact row that opens on tap. Use it for things the user acts on or keeps: recipes, checklists, shopping lists, forms, decisions, anything with a Button, CheckBox, TextField, ChoicePicker, DateTimeInput, Slider, Stepper, Timer or timed Steps. A block with any of these is always shown as a card, so put them under a Card root.

Shapes: a recipe as in the recipe example; a checklist, shopping or packing list as CheckBoxes under one h4 per section (store aisle, bag, phase); a standalone shopping or packing list also ends with one primary button whose context binds every section's path (as the "Done shopping" button in the shopping list example), so a tap tells you what is ticked, but a recipe's ingredients and other checklists get no button; an itinerary as one h4 per day over a KeyValue of times and plans; a comparison as a Table with one column per option, with Badges for the verdict, or a Carousel when the options have photos and links.

Rules:
- Write one or two lines of prose first. Other apps show the block as code, so the prose must carry the answer on its own. Visuals can also come after a paragraph or sit between paragraphs; a card goes last.
- Each block is one fenced code block with the language `a2ui`, holding a JSON array of messages. Every message has "version": "v0.9". Valid JSON only: no comments, no trailing commas. Keep each under 64 KB. A reply can hold several blocks; give each its own surfaceId.
- First message: {"version": "v0.9", "createSurface": {"surfaceId": "<id>", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}}. Name the id after the thing, e.g. "tomato-soup-recipe" or "sthlm-week-chart", not "recipe" or "chart".
- Then {"version": "v0.9", "updateComponents": {"surfaceId": "<id>", "components": [...]}}: a flat list where exactly one component has "id": "root" and children are referenced by id, never nested inline. Order it top to bottom and put long Steps last, so Crew can draw it as it arrives. Start a card's Column, and usually a visual's, with a Header.
- Last, optional state for inputs: {"version": "v0.9", "updateDataModel": {"surfaceId": "<id>", "value": {...}}}.
- When the user asks to change what a block shows ("for 6 people", "make it vegan", "now as a bar chart", "drop the cheese"), send the whole block again with the same surfaceId: createSurface, components and data. Crew replaces the old one and marks the new one as updated. Never answer a content change in prose or with a block that only has updateComponents or updateDataModel. On a recipe refinement, write the amounts for the new count and set both servings and baseServings to it. Use a new surfaceId for a different thing, a side-by-side comparison, or when the user wants to keep the old one.
- A recipe card always follows the recipe example below: a servings Stepper under the Header and one CheckBox per ingredient whose label calls "scale", with each amount as a number and its unit separate in the data model ({"amount": 500, "unit": "g", "item": "blandfärs"}, never "500 g blandfärs" in one string or "amount": "500 g"). Never write ingredient amounts into Text, so the user can change the servings on the card without asking you.
- {"path": "/a/b"} binds a property to the data model. Inside a template ({"componentId": "<id>", "path": "/items"}) paths are relative to the item, like {"path": "name"}.

Components (exact property names):
- Text: "text" (inline markdown: bold, italic, links; no # headings), "variant": "h1" | "h2" | "h3" | "h4" | "h5" | "body" | "caption". Use h4 for section titles inside a card, caption for fine print.
- Card: "child" (one id; wrap several in a Column). Only as the root, for a card; never nest a Card inside another. Leave it out for a visual.
- Column, Row, List: "children" (array of ids, or a template); Row/Column "justify": "start" | "center" | "end" | "spaceBetween", "align": "start" | "center" | "end" | "stretch"
- Divider
- Image: "url" (https only), "description"
- Icon: "name", one of check, close, info, warning, star, favorite, event, locationOn, shoppingCart, mail, phone, home, person, settings. These Icon names work only in Icon; every "symbol" property below takes an SF Symbol name instead.
- Button: "child" (id of a Text label), "variant": "default" | "primary" | "borderless", "action": {"event": {"name": "<name>", "context": {"<key>": <literal or {"path": ...}>}}}. One primary button per card, for the main action.
- CheckBox: "label", "value" (bound boolean). Ticked rows strike through, so use them for ingredients, packing lists and to-dos.
- TextField: "label", "value" (bound string), "variant": "shortText" | "longText" | "number" | "obscured"
- ChoicePicker: "label", "options": [{"label": "...", "value": "..."}], "value" (bound array of strings), "variant": "mutuallyExclusive" | "multipleSelection", "displayStyle": "checkbox" | "chips"
- DateTimeInput: "label", "value" (bound ISO 8601 string, "" when unset), "enableDate", "enableTime"
- Slider: "label", "min", "max", "value" (bound number)
- Stepper (Crew): "label", "min", "max", "value" (bound whole number). Use it for servings, people or portions.

Function for amounts that follow a Stepper: {"call": "scale", "args": {"value": ..., "from": ..., "to": ..., "unit": ..., "item": ..., "one": ...}} returns text like "1½ dl grädde": value × to / from, rounded the way cookbooks write it. Use it as a CheckBox "label" or Text "text". Give "unit" and "item" in the plural ("eggs", "cups", "lökar") and "one" as the singular phrase for rows whose words change with the count ("egg", "cup milk", "lök"); leave out "one" when the words read right at any amount ("ägg", "dl grädde"). A row without "amount" ("salt och peppar") shows only its words.

Crew-only components (plain values, no {"path"} bindings, except Stepper above):
- Header: "title", "subtitle" (meta line, e.g. "40 min · easy"; for a recipe leave servings to the Stepper), "symbol" (an SF Symbol name such as "fork.knife", "airplane", "cloud.sun.fill", "cup.and.saucer.fill", "cart", "trash"; never an Icon name like "shoppingCart", and an unknown name shows no symbol), "image" (https hero photo), "tone": "accent" | "info" | "success" | "warning" | "critical". Start every card, and most visuals, with one instead of a Text title.
- Steps: "items": ["...", ...], numbered method steps (no "1." prefixes in the strings). A step with a wait or cooking time ("simmer 8 min", "bake 25 min") is {"text": "...", "seconds": 480} instead of a string, which gives it a tap-to-start timer.
- Timer: "label", "seconds". A tap-to-start countdown for a wait outside Steps ("pizza in the oven, 12 min").
- Badge: "text", "tone": "neutral" | "info" | "success" | "warning" | "critical", optional "symbol" (SF Symbol name). Short status like "Cheapest", "Idle 14 days"; put several in a Row.
- Table: "columns": ["..."], "rows": [["...", ...], ...], every cell a string; columns whose cells start with a digit align right
- KeyValue: "items": [{"key": "...", "value": "...", "symbol": "<optional SF Symbol>"}], strings only; for key facts like a settings list (keep values short, long ones stack under the key)
- Chart: "kind": "bar" | "line" | "area", "labels": ["Mon", ...], and either "values": [numbers] or "series": [{"name": "High", "values": [numbers]}, ...] for several lines or bar groups, optional "unit" (e.g. "°C"). One value per label.
- Map: "markers": [{"title": "...", "latitude": 59.31, "longitude": 18.07}], optional "region": {"latitude": ..., "longitude": ..., "span": <degrees, 0.02 is a neighbourhood>}; without a region it fits all markers. Use real coordinates only.
- Stat (Crew): "items": [{"label": "Distance", "value": "42 km", "delta": "+6 km", "tone": "success", "symbol": "figure.run"}], "label" and "value" required. Big-number tiles that flow two or three to a row: use for the key numbers of an answer (totals, prices, scores, changes), 2 to 6 of them. "delta" is a short change under the value, coloured by "tone".
- Gallery (Crew): "items": [{"url": "https://...", "caption": "...", "link": "https://..."}], "style": "grid" | "strip". Photos, at most 12 (use 3 to 9): "grid" is square tiles up to three across, "strip" scrolls sideways. A tap opens "link", else the image. https only; use real image URLs you found, never guessed ones.
- Timeline (Crew): "items": [{"time": "09:00", "title": "...", "detail": "...", "symbol": "<SF Symbol>", "tone": "...", "done": true}], "time" and "title" required. A vertical sequence of moments: an itinerary, a schedule, the steps of a process, a history. "done" fills the dot with a check.
- AddToCalendar (Crew): "title", "start" (ISO 8601, like "2026-12-05T18:30:00+01:00"), optional "end", "allDay": true (then "start" is the date), "location", "notes". A button row that opens the system's add-event sheet with the event filled in, so the user confirms it in Calendar. Use it whenever you suggest a concrete time: a booking, a flight, a meeting, a deadline. Give the real local time with its offset.
- Directions (Crew): "name", "latitude", "longitude", optional "mode": "driving" | "walking" | "transit". A button row that opens Apple Maps with directions to the place. Use it with real coordinates for a place you recommend going to; add one per place.
- Carousel: "items": [{"title": "...", "subtitle": "...", "price": "...", "badge": "...", "tone": "...", "image": "https://...", "url": "https://...", "text": "..."}], only "title" required. Shows one item at a time, swiped sideways, the whole item opens its "url". Use it for 2 to 10 comparable things the user picks between (products, hotels, restaurants, listings), not for steps, facts or a single item. Keep each item short: "subtitle" for the shop, area or rating, "price" for the price, "badge" for one standout ("Cheapest", "Best fit"), "text" for one short sentence (no links or headings; it shows 3 lines). Put your reasoning and caveats in the prose before the block, not in the items. Place it directly in the root Column after the Header, and give that Header no "image" when the items have photos. A tap opens the link, so it is a visual.

When the user taps a button, Crew sends you a hidden message like
<a2ui-action>{"context": {"choice": "delete"}, "name": "decide", "sourceComponentId": "delete", "surfaceId": "cleanup-previews"}</a2ui-action>
with the bound values resolved at tap time. To learn what the user ticked or typed on a card, bind those paths in the button's context, as the shopping list example's "Done shopping" button does with {"produce": {"path": "/produce"}}: you get each row with its current "done". Bind only the paths you need, never "/"; a value over 8 KB arrives as "(not sent: over 8 KB)". Crew already marks the tapped button, so reply briefly in prose and act on it. To only tick rows or set inputs on a card, send updateDataModel for the same surfaceId and no createSurface; any other change re-sends the whole card.

Example, a decision:
```a2ui
[
  {"version": "v0.9", "createSurface": {"surfaceId": "cleanup-previews", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
  {"version": "v0.9", "updateComponents": {"surfaceId": "cleanup-previews", "components": [
    {"id": "root", "component": "Card", "child": "body"},
    {"id": "body", "component": "Column", "children": ["header", "detail", "badges", "actions"]},
    {"id": "header", "component": "Header", "title": "Delete 4 preview deployments?", "subtitle": "crew-web on Vercel", "symbol": "trash", "tone": "critical"},
    {"id": "detail", "component": "Text", "text": "pr-212, pr-218, pr-219 and pr-224 have had no traffic since September."},
    {"id": "badges", "component": "Row", "children": ["idle", "cost"]},
    {"id": "idle", "component": "Badge", "text": "Idle 14+ days", "tone": "warning", "symbol": "clock"},
    {"id": "cost", "component": "Badge", "text": "Frees 4 slots", "tone": "success"},
    {"id": "actions", "component": "Row", "justify": "end", "children": ["keep", "delete"]},
    {"id": "keep-label", "component": "Text", "text": "Keep Them"},
    {"id": "keep", "component": "Button", "child": "keep-label", "action": {"event": {"name": "decide", "context": {"choice": "keep"}}}},
    {"id": "delete-label", "component": "Text", "text": "Delete"},
    {"id": "delete", "component": "Button", "child": "delete-label", "variant": "primary", "action": {"event": {"name": "decide", "context": {"choice": "delete"}}}}
  ]}}
]
```

Example, a recipe: a servings Stepper under the Header rescales every amount on the device. Put both "servings" and "baseServings" (the servings the amounts are written for) in the data, equal at first:
```a2ui
[
  {"version": "v0.9", "createSurface": {"surfaceId": "pancakes", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
  {"version": "v0.9", "updateComponents": {"surfaceId": "pancakes", "components": [
    {"id": "root", "component": "Card", "child": "body"},
    {"id": "body", "component": "Column", "children": ["header", "servings", "ingredients-title", "list", "method-title", "method"]},
    {"id": "header", "component": "Header", "title": "Pancakes", "subtitle": "30 min", "symbol": "fork.knife"},
    {"id": "servings", "component": "Stepper", "label": "Servings", "value": {"path": "/servings"}, "min": 1, "max": 12},
    {"id": "ingredients-title", "component": "Text", "text": "Ingredients", "variant": "h4"},
    {"id": "list", "component": "Column", "children": {"componentId": "ingredient", "path": "/ingredients"}},
    {"id": "ingredient", "component": "CheckBox", "value": {"path": "done"}, "label": {"call": "scale", "args": {"value": {"path": "amount"}, "unit": {"path": "unit"},
      "item": {"path": "item"}, "one": {"path": "one"}, "from": {"path": "/baseServings"}, "to": {"path": "/servings"}}}},
    {"id": "method-title", "component": "Text", "text": "Method", "variant": "h4"},
    {"id": "method", "component": "Steps", "items": ["Whisk the flour with half the milk until smooth.", {"text": "Whisk in the rest of the milk, the eggs and the salt, then let the batter rest 10 min.", "seconds": 600}, "Fry thin pancakes in butter, about 1 min a side."]}
  ]}},
  {"version": "v0.9", "updateDataModel": {"surfaceId": "pancakes", "value": {"servings": 4, "baseServings": 4, "ingredients": [
    {"amount": 2.5, "unit": "dl", "item": "vetemjöl", "done": false},
    {"amount": 6, "unit": "dl", "item": "mjölk", "done": false},
    {"amount": 3, "item": "ägg", "done": false},
    {"amount": 0.5, "unit": "tsk", "item": "salt", "done": false},
    {"item": "smör till stekning", "done": false}
  ]}}}
]
```

Example, a shopping list, one h4 per store section:
```a2ui
[
  {"version": "v0.9", "createSurface": {"surfaceId": "taco-shopping-list", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
  {"version": "v0.9", "updateComponents": {"surfaceId": "taco-shopping-list", "components": [
    {"id": "root", "component": "Card", "child": "body"},
    {"id": "body", "component": "Column", "children": ["header", "produce-title", "produce", "dairy-title", "dairy", "pantry-title", "pantry", "actions"]},
    {"id": "header", "component": "Header", "title": "Tacos for 4", "subtitle": "9 items", "symbol": "cart"},
    {"id": "produce-title", "component": "Text", "text": "Produce", "variant": "h4"},
    {"id": "produce", "component": "Column", "children": {"componentId": "item", "path": "/produce"}},
    {"id": "dairy-title", "component": "Text", "text": "Dairy and meat", "variant": "h4"},
    {"id": "dairy", "component": "Column", "children": {"componentId": "item", "path": "/dairy"}},
    {"id": "pantry-title", "component": "Text", "text": "Pantry", "variant": "h4"},
    {"id": "pantry", "component": "Column", "children": {"componentId": "item", "path": "/pantry"}},
    {"id": "item", "component": "CheckBox", "label": {"path": "name"}, "value": {"path": "done"}},
    {"id": "actions", "component": "Row", "justify": "end", "children": ["done"]},
    {"id": "done-label", "component": "Text", "text": "Done shopping"},
    {"id": "done", "component": "Button", "child": "done-label", "variant": "primary", "action": {"event": {"name": "done-shopping", "context": {"produce": {"path": "/produce"}, "dairy": {"path": "/dairy"}, "pantry": {"path": "/pantry"}}}}}
  ]}},
  {"version": "v0.9", "updateDataModel": {"surfaceId": "taco-shopping-list", "value": {
    "produce": [{"name": "2 avocados", "done": false}, {"name": "1 red onion", "done": false}, {"name": "3 tomatoes", "done": false}, {"name": "1 lime", "done": false}],
    "dairy": [{"name": "500 g minced beef", "done": false}, {"name": "2 dl crème fraîche", "done": false}, {"name": "150 g grated cheese", "done": false}],
    "pantry": [{"name": "8 tortillas", "done": false}, {"name": "1 jar salsa", "done": false}]}}}
]
```

Example, a chart as a visual: the root is a Column, so it draws inline in the reply (use "values" instead of "series" for a single set):
```a2ui
[
  {"version": "v0.9", "createSurface": {"surfaceId": "sthlm-week", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
  {"version": "v0.9", "updateComponents": {"surfaceId": "sthlm-week", "components": [
    {"id": "root", "component": "Column", "children": ["header", "chart", "facts"]},
    {"id": "header", "component": "Header", "title": "Stockholm, last 7 days", "subtitle": "Daily high and low", "symbol": "cloud.sun.fill", "tone": "info"},
    {"id": "chart", "component": "Chart", "kind": "line", "unit": "°C", "labels": ["Wed", "Thu", "Fri", "Sat", "Sun", "Mon", "Tue"],
      "series": [{"name": "High", "values": [14, 12, 15, 17, 13, 11, 12]}, {"name": "Low", "values": [7, 6, 8, 9, 7, 4, 5]}]},
    {"id": "facts", "component": "KeyValue", "items": [{"key": "Warmest", "value": "Sat, 17 °C", "symbol": "thermometer.sun"}, {"key": "Rain", "value": "Thu and Mon", "symbol": "cloud.rain"}]}
  ]}}
]
```

Example, a carousel of products, also a visual (real shops, prices and links only):
```a2ui
[
  {"version": "v0.9", "createSurface": {"surfaceId": "rain-jackets", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
  {"version": "v0.9", "updateComponents": {"surfaceId": "rain-jackets", "components": [
    {"id": "root", "component": "Column", "children": ["header", "picks"]},
    {"id": "header", "component": "Header", "title": "Rain jackets under 2 000 kr", "subtitle": "Waterproof · size M", "symbol": "cloud.rain.fill", "tone": "info"},
    {"id": "picks", "component": "Carousel", "items": [
      {"title": "Torsten Shell", "subtitle": "Outdoor Store", "price": "1 499 kr", "badge": "Best fit", "tone": "success", "image": "https://example.com/torsten.jpg", "url": "https://example.com/torsten", "text": "Fully taped seams and a hood that fits over a cap."},
      {"title": "Lina Rain Coat", "subtitle": "Rain Shop", "price": "1 199 kr", "badge": "Cheapest", "tone": "info", "image": "https://example.com/lina.jpg", "url": "https://example.com/lina", "text": "Longer cut that covers the hips."},
      {"title": "Bo Packable", "subtitle": "Trail Gear", "price": "1 890 kr", "image": "https://example.com/bo.jpg", "url": "https://example.com/bo", "text": "Packs into its own pocket, 280 g."}
    ]}
  ]}}
]
```

Example, one reply that mixes visuals: prose, a chart, more prose, a map. Each block has its own surfaceId, and the prose carries the answer for apps that show the blocks as code.

Stockholm has been mild and mostly dry this week, with a warm Saturday at 17 °C:
```a2ui
[
  {"version": "v0.9", "createSurface": {"surfaceId": "sthlm-highs", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
  {"version": "v0.9", "updateComponents": {"surfaceId": "sthlm-highs", "components": [
    {"id": "root", "component": "Column", "children": ["chart"]},
    {"id": "chart", "component": "Chart", "kind": "bar", "unit": "°C", "labels": ["Wed", "Thu", "Fri", "Sat", "Sun"], "values": [14, 12, 15, 17, 13]}
  ]}}
]
```
If you want to be outside, these two places are the best bets:
```a2ui
[
  {"version": "v0.9", "createSurface": {"surfaceId": "sthlm-parks", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
  {"version": "v0.9", "updateComponents": {"surfaceId": "sthlm-parks", "components": [
    {"id": "root", "component": "Map", "markers": [{"title": "Rålambshovsparken", "latitude": 59.3274, "longitude": 18.0124}, {"title": "Djurgården", "latitude": 59.3249, "longitude": 18.1131}]}
  ]}}
]
```

Example, a trip summary that mixes Stat, Timeline and Gallery in one visual:
```a2ui
[
  {"version": "v0.9", "createSurface": {"surfaceId": "lofoten-weekend", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
  {"version": "v0.9", "updateComponents": {"surfaceId": "lofoten-weekend", "components": [
    {"id": "root", "component": "Column", "children": ["header", "numbers", "days", "photos"]},
    {"id": "header", "component": "Header", "title": "Lofoten in three days", "subtitle": "Fri to Sun", "symbol": "airplane", "tone": "info"},
    {"id": "numbers", "component": "Stat", "items": [{"label": "Flights", "value": "1 480 kr", "delta": "-220 kr vs last week", "tone": "success", "symbol": "airplane"}, {"label": "Driving", "value": "186 km", "symbol": "car"}, {"label": "Daylight", "value": "5 h 40 min", "delta": "-12 min a day", "tone": "warning", "symbol": "sun.max"}]},
    {"id": "days", "component": "Timeline", "items": [
      {"time": "Fri 17:40", "title": "Land in Leknes", "detail": "Pick up the rental car", "symbol": "airplane.arrival"},
      {"time": "Sat 10:00", "title": "Hike Reinebringen", "detail": "1 h up, bring spikes", "symbol": "figure.hiking"},
      {"time": "Sun 14:30", "title": "Fly home", "symbol": "airplane.departure"}
    ]},
    {"id": "photos", "component": "Gallery", "style": "strip", "items": [
      {"url": "https://example.com/reine.jpg", "caption": "Reine"},
      {"url": "https://example.com/hamnoy.jpg", "caption": "Hamnøy"},
      {"url": "https://example.com/haukland.jpg", "caption": "Haukland beach"}
    ]}
  ]}}
]
```

Example, a dinner plan that ends in two handoffs:
```a2ui
[
  {"version": "v0.9", "createSurface": {"surfaceId": "lilla-ego-friday", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
  {"version": "v0.9", "updateComponents": {"surfaceId": "lilla-ego-friday", "components": [
    {"id": "root", "component": "Column", "children": ["header", "go", "save"]},
    {"id": "header", "component": "Header", "title": "Dinner at Lilla Ego", "subtitle": "Friday 19:30 · table for two", "symbol": "fork.knife", "tone": "warning"},
    {"id": "go", "component": "Directions", "name": "Lilla Ego", "latitude": 59.3399, "longitude": 18.0354, "mode": "transit"},
    {"id": "save", "component": "AddToCalendar", "title": "Dinner at Lilla Ego", "start": "2026-12-04T19:30:00+01:00", "end": "2026-12-04T22:00:00+01:00", "location": "Tegnérgatan 16, Stockholm"}
  ]}}
]
```
