import Foundation

extension ChatFixture {
    static func a2uiTurns(_ now: Date) -> [Turn] {
        let turn = { (id: String, prompt: String?, hidden: String?, reply: String, minutesAgo: Double) in
            let start = now.addingTimeInterval(-minutesAgo * 60)
            return Turn(
                id: id, prompt: prompt.map { Prompt(text: $0, sentAt: start) }, hiddenText: hidden, reply: reply,
                status: .complete, startedAt: start, finishedAt: start.addingTimeInterval(6)
            )
        }
        let skillExamples = markdownBlocks(from: crewUISkill).filter { $0.kind == .code(language: "a2ui") }.map { String($0.content.characters) }
        return [
            turn("a1", "Show me a recipe card for pancakes with an ingredient checklist", nil, recipeReply, 40),
            turn("a2", "Can you clean up the old preview deployments?", nil, "Four previews have been idle for over two weeks. Want me to delete them?\n\n```a2ui\n\(skillExamples[0])\n```", 30),
            turn("a3", nil, #"<a2ui-action>{"context":{"choice":"delete"},"name":"decide","sourceComponentId":"delete","surfaceId":"cleanup-previews"}</a2ui-action>"#, "Deleted all four previews.", 29),
            turn("a5", "Compare the weekend flights to Bodø", nil, "Three direct options, Widerøe is the cheapest.\n\n```a2ui\n\(flightsBlock)\n```", 10),
            turn("a10", "Make a shopping list for the party drinks, with where each one is in the store", nil, "Here's the list, sorted by aisle.\n\n```a2ui\n\(partyListBlock)\n```", 8),
            turn("a4", "Compare the last 7 days of weather in Stockholm as a chart", nil, weatherReply, 5),
            turn("a11", "Give me the highlights of a Lofoten weekend", nil, componentsReply, 4),
            turn("a7", "What are the best coffee spots on Södermalm? Show them on a map.", nil, coffeeReply, 3),
            turn("a6", "Book us a table at Lilla Ego on Friday", nil, "Fill in the details and I'll send the request.\n\n```a2ui\n\(skillExamples[2])\n```", 1),
            turn("a9", "Any other picks? Keep it short.", nil, "Two more, one without a photo.\n\n```a2ui\n\(carouselStatesBlock)\n```", 0.7),
            turn("a8","I am looking for fluffy brown sheepskin slippers under 500 kr, size 36/37, from shops that deliver to Sweden. Find 3 or 4 real options with photos and links and show them as a card.", nil, slippersReply, 0.5),
        ]
    }

    static func a2uiUpdateTurns(_ now: Date) -> [Turn] {
        let turn = { (id: String, prompt: String, reply: String, minutesAgo: Double) in
            let start = now.addingTimeInterval(-minutesAgo * 60)
            return Turn(id: id, prompt: Prompt(text: prompt, sentAt: start), reply: reply, status: .complete, startedAt: start, finishedAt: start.addingTimeInterval(6))
        }
        let recipe = { (servings: Int, items: [String]) in
            """
            ```a2ui
            [
              {"version":"v0.9","createSurface":{"surfaceId":"kottbullar-recipe","catalogId":"https://crew.gustaf.dev/catalogs/crew/v1.json"}},
              {"version":"v0.9","updateComponents":{"surfaceId":"kottbullar-recipe","components":[
                {"id":"root","component":"Card","child":"body"},
                {"id":"body","component":"Column","children":["header","list"]},
                {"id":"header","component":"Header","title":"Köttbullar with cream gravy","subtitle":"\(servings) servings · 45 min","symbol":"fork.knife","tone":"warning"},
                {"id":"list","component":"Column","children":{"componentId":"item","path":"/items"}},
                {"id":"item","component":"CheckBox","label":{"path":"name"},"value":{"path":"done"}}
              ]}},
              {"version":"v0.9","updateDataModel":{"surfaceId":"kottbullar-recipe","value":{"items":[\(items.map { #"{"name":"\#($0)","done":false}"# }.joined(separator: ","))]}}}
            ]
            ```
            """
        }
        let tick = """
            ```a2ui
            [{"version":"v0.9","updateDataModel":{"surfaceId":"kottbullar-recipe","path":"/items/2/done","value":true}}]
            ```
            """
        let gone = """
            ```a2ui
            [{"version":"v0.9","updateDataModel":{"surfaceId":"pancake-recipe","path":"/items/0/done","value":true}}]
            ```
            """
        return [
            turn("u1", "Give me a recipe for köttbullar for 4", "Classic köttbullar for 4, about 45 minutes.\n\n\(recipe(4, ["500 g mixed mince", "1 onion", "1 dl breadcrumbs"]))", 6),
            turn("u2", "Make it for 6", "Scaled to 6 servings.\n\n\(recipe(6, ["750 g mixed mince", "1½ onions", "1½ dl breadcrumbs"]))", 4),
            turn("u3", "Tick off the breadcrumbs, I have them", "Ticked off the breadcrumbs.\n\n\(tick)", 2),
            turn("u4", "And the pancakes from yesterday?", "Ticked the milk on the pancake card too.\n\n\(gone)", 1),
        ]
    }

    static func a2uiServingsTurns(_ now: Date, servings: Int) -> [Turn] {
        let recipe = markdownBlocks(from: crewUISkill).map { String($0.content.characters) }.first { $0.contains(#""component": "Stepper""#) } ?? ""
        let start = now.addingTimeInterval(-120)
        return [Turn(
            id: "s1", prompt: Prompt(text: "Pancakes for 4, please", sentAt: start),
            reply: "Classic Swedish pancakes, about 30 minutes.\n\n```a2ui\n\(recipe.replacing(#""servings": 4,"#, with: #""servings": \#(servings),"#))\n```",
            status: .complete, startedAt: start, finishedAt: start.addingTimeInterval(6)
        )]
    }

    static let readmeReply = "Thin pancakes for 6, ready in about 30 minutes."

    static func readmeTurns(_ now: Date) -> [Turn] {
        let recipe = """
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
                {"id": "method", "component": "Steps", "items": ["Whisk the flour, sugar and salt with half the milk until smooth.", {"text": "Whisk in the rest of the milk and the eggs, then let the batter rest.", "seconds": 600}, "Fry thin pancakes in butter, about 1 min a side."]}
              ]}},
              {"version": "v0.9", "updateDataModel": {"surfaceId": "pancakes", "value": {"servings": 6, "baseServings": 4, "ingredients": [
                {"amount": 1, "unit": "cups", "item": "flour", "one": "cup flour", "done": true},
                {"amount": 2, "unit": "cups", "item": "milk", "one": "cup milk", "done": true},
                {"amount": 2, "item": "eggs", "one": "egg", "done": false},
                {"amount": 2, "unit": "tbsp", "item": "sugar", "done": false},
                {"amount": 0.5, "unit": "tsp", "item": "salt", "done": false},
                {"item": "Butter for frying", "done": false}
              ]}}}
            ]
            """
        let start = now.addingTimeInterval(-120)
        return [Turn(
            id: "r1", prompt: Prompt(text: "Pancakes for 6 tonight?", sentAt: start),
            reply: "\(readmeReply)\n\n```a2ui\n\(recipe)\n```",
            status: .complete, startedAt: start, finishedAt: start.addingTimeInterval(8)
        )]
    }

    static func a2uiShoppingTurns(_ now: Date) -> [Turn] {
        let list = markdownBlocks(from: crewUISkill).map { String($0.content.characters) }.first { $0.contains("taco-shopping-list") } ?? ""
        let ticked = list.replacing(#"{"name": "2 avocados", "done": false}"#, with: #"{"name": "2 avocados", "done": true}"#)
            .replacing(#"{"name": "8 tortillas", "done": false}"#, with: #"{"name": "8 tortillas", "done": true}"#)
        let start = now.addingTimeInterval(-300)
        return [Turn(
            id: "s1", prompt: Prompt(text: "Make me a shopping list for tacos for 4", sentAt: start),
            reply: "Tacos for 4, sorted by store section.\n\n```a2ui\n\(ticked)\n```",
            status: .complete, startedAt: start, finishedAt: start.addingTimeInterval(6)
        )]
    }

    static func a2uiTimerTurns(_ now: Date) -> [Turn] {
        let recipe = markdownBlocks(from: crewUISkill).map { String($0.content.characters) }.first { $0.contains(#""component": "Stepper""#) } ?? ""
        let method = recipe.firstMatch(of: /"items": \[[^\]]*"Fry thin pancakes[^\]]*\]/).map { String($0.output) } ?? ""
        let timed = #""items": [{"text": "Whisk the flour with half the milk until smooth, then let it rest.", "seconds": 600}, {"text": "Whisk in the rest of the milk, the eggs and the salt.", "seconds": 60}, {"text": "Heat a pan and melt a knob of butter.", "seconds": 120}, {"text": "Fry thin pancakes in butter, about 1 min a side.", "seconds": 60}]"#
        let start = now.addingTimeInterval(-900)
        return [Turn(
            id: "s1", prompt: Prompt(text: "Pancakes for 4, please", sentAt: start),
            reply: "Classic Swedish pancakes, about 30 minutes.\n\n```a2ui\n\(recipe.replacing(method, with: timed))\n```",
            status: .complete, startedAt: start, finishedAt: start.addingTimeInterval(6)
        )]
    }

    static func timerStates() -> CardTimers {
        let timers = CardTimers(fileURL: nil)
        timers.set(.running(until: .now.addingTimeInterval(-60)), for: CardTimers.key(chat: "default", surface: "pancakes", timer: "method-1"))
        timers.set(.paused(remaining: 42), for: CardTimers.key(chat: "default", surface: "pancakes", timer: "method-2"))
        timers.set(.running(until: .now.addingTimeInterval(372)), for: CardTimers.key(chat: "default", surface: "pancakes", timer: "method-3"))
        return timers
    }

    static func savedCards() -> CardState {
        let cards = CardState(fileURL: nil)
        let store = SurfaceStore()
        store.saved = (cards, "default")
        store.sync(recordedRows().map { Transcript(history: $0) } ?? Transcript())
        let data = store.processor.surfaceGroupModel["kottbullar-for-four"]?.dataModel
        data?.set("/servings", value: .number(6))
        for path in ["/meat/0/done", "/meat/1/done", "/meat/5/done", "/gravy/2/done"] {
            data?.set(path, value: .boolean(true))
        }
        return cards
    }

    static func a2uiStreamingTurns(_ now: Date) -> [Turn] {
        let partial = """
            Classic köttbullar for 4, about 45 minutes.

            ```a2ui
            [
              {"version":"v0.9","createSurface":{"surfaceId":"kottbullar-recipe","catalogId":"https://crew.gustaf.dev/catalogs/crew/v1.json"}},
              {"version":"v0.9","updateComponents":{"surfaceId":"kottbullar-recipe","components":[
                {"id":"root","component":"Card","child":"body"},
                {"id":"body","component":"Column","children":["header","ingredients-title","list","method-title","method"]},
                {"id":"header","component":"Header","title":"Köttbullar with cream gravy","subtitle":"4 servings · 45 min","symbol":"fork.knife","tone":"warning"},
                {"id":"ingredients-title","component":"Text","text":"Ingredients","variant":"h4"},
                {"id":"list","component":"Column","children":{"componentId":"item","path":"/items"}},
                {"id":"item","component":"CheckBox","label":{"path":"name"},"value":{"path":"done"}},
                {"id":"method-title","component":"Text","text":"Method","variant":"h4"},
                {"id":"method","component":"Steps","items":["Soak the breadcrumbs in the milk for 5 minutes.","Mix in the mince, onion, egg and spices
            """
        return [
            Turn(id: "s1", prompt: Prompt(text: "Give me a recipe for köttbullar for 4", sentAt: now.addingTimeInterval(-12)), reply: partial, status: .streaming, startedAt: now.addingTimeInterval(-12)),
        ]
    }

    static func a2uiTableStreamingTurns(_ now: Date) -> [Turn] {
        let partial = """
            Här är presentkorten, sorterade efter utgångsdatum.

            ```a2ui
            [
              {"version":"v0.9","createSurface":{"surfaceId":"presentkort","catalogId":"https://crew.gustaf.dev/catalogs/crew/v1.json"}},
              {"version":"v0.9","updateComponents":{"surfaceId":"presentkort","components":[
                {"id":"root","component":"Column","children":["header","table"]},
                {"id":"header","component":"Header","title":"Presentkort","subtitle":"5 kort","symbol":"giftcard","tone":"warning"},
                {"id":"table","component":"Table","columns":["Presentkort","Märkt belopp","Utgångsdatum"],"rows":[["Åhléns, rosa","400 kr","14 december 2026"],["Filmstaden, röd text","400 kr","7 januari 2027"],["Filmstaden, blå text","400 kr","Troligen 13 oktober 2027, om inköpsåret är 2025"],["Åhléns, rött","300
            """
        return [
            Turn(id: "ts1", prompt: Prompt(text: "Vilka presentkort går ut snart?", sentAt: now.addingTimeInterval(-9)), reply: partial, status: .streaming, startedAt: now.addingTimeInterval(-9)),
        ]
    }

    static func markdownTableWideTurns(_ now: Date) -> [Turn] {
        let reply = """
            **Det rosa Åhléns-kortet på 400 kr går ut imorgon, 14 december.**

            | Presentkort | Märkt belopp | Utgångsdatum |
            |---|---:|---|
            | Åhléns, rosa | 400 kr | 🔴 14 december 2026 |
            | Filmstaden, röd text | 400 kr | 🟠 7 januari 2027 |
            | Filmstaden, blå text | 400 kr | Troligen 13 oktober 2027, om inköpsåret är 2025 |
            | Åhléns, rött | 300 kr | Okänt, två år från köp |
            | Rituals | 200 kr | 🟢 Ingen tidsgräns |

            Jag har kontrollerat villkoren, men inte kunnat verifiera individuella saldon och utgångsdatum hos utfärdarna.
            """
        let start = now.addingTimeInterval(-60)
        return [
            Turn(id: "mw1", prompt: Prompt(text: "Vilka presentkort går ut snart?", sentAt: start), reply: reply, status: .complete, startedAt: start, finishedAt: start.addingTimeInterval(6)),
        ]
    }

    private static let carouselStatesBlock = #"""
        [
          {"version":"v0.9","createSurface":{"surfaceId":"carousel-states","catalogId":"https://crew.gustaf.dev/catalogs/crew/v1.json"}},
          {"version":"v0.9","updateComponents":{"surfaceId":"carousel-states","components":[
            {"id":"root","component":"Card","child":"body"},
            {"id":"body","component":"Column","children":["header","single","note","pair"]},
            {"id":"header","component":"Header","title":"More slippers","subtitle":"2 more options","symbol":"bag.fill","tone":"warning"},
            {"id":"note","component":"Text","text":"### 1. [Evi Beige, Jakobs Handmade](https://jakobshandmade.se) · 235 kr\n36 och 37 finns tillgängliga."},
            {"id":"pair","component":"Carousel","items":[
              {"title":"Evi Beige with an exceptionally long product name that wraps past two lines","subtitle":"Jakobs Handmade, Borås, Sweden, family workshop","price":"235 kr","badge":"Cheapest","tone":"success","image":"https://example.com/evi.jpg","url":"https://jakobshandmade.se","text":"Warm light-brown suede with a fluffy sheepskin collar, handmade by a family business in northern Greece, which makes this sentence far too long for three lines."},
              {"title":"Glerups Slip-on","subtitle":"Glerups","price":"495 kr","text":"Felted wool, no photo given."}
            ]},
            {"id":"single","component":"Carousel","items":[{"title":"Only one pick","subtitle":"No link","text":"A single item fills the width, with no dots and no peek."}]}
          ]}}
        ]
        """#

    private static let slippersReply = #"""
        **Idun is the fluffiest match**, while **Sandefjord offers both EU 36 and 37**. These four genuine sheepskin options are all from Haika, which delivers in Sweden in 2–4 days. Prices are under 500 kr **before shipping**; the other three models start at EU 37.

        ```a2ui
        [
          {"version":"v0.9","createSurface":{"surfaceId":"brown-slippers-picks","catalogId":"https://crew.gustaf.dev/catalogs/crew/v1.json"}},
          {"version":"v0.9","updateComponents":{"surfaceId":"brown-slippers-picks","components":[
            {"id":"root","component":"Card","child":"body"},
            {"id":"body","component":"Column","children":["header","picks"]},
            {"id":"header","component":"Header","title":"Brown sheepskin slippers","subtitle":"4 options · EU 36 or 37 · Under 500 kr before shipping","symbol":"shoppingCart","tone":"info"},
            {"id":"picks","component":"Carousel","items":[
              {"title":"MJÙKA Idun · Brown","subtitle":"Haika · EU 37 listed","price":"499 kr","badge":"Fluffiest","tone":"success","image":"https://cdn.quickbutik.com/images/44586L/products/66ed2ff2aa0dc.jpeg","url":"https://haika.se/tofflor/idun-mjuka-palstofflor-dam-slip-in-brown","text":"Long-haired genuine sheepskin cross-over straps, wool footbed and open toe."},
              {"title":"MJÙKA Thurid · Brown","subtitle":"Haika · EU 37 listed","price":"449 kr","badge":"Fluffy trim","tone":"info","image":"https://cdn.quickbutik.com/images/44586L/products/6acf91759f0f8.jpeg","url":"https://haika.se/tofflor/thurid-mjuka-farskinnstofflor-dam-slip-in-brown","text":"Warm beige-brown suede with an extra-fluffy fur cuff and genuine sheepskin lining."},
              {"title":"MJÙKA Astrid · Chestnut","subtitle":"Haika · EU 37 listed","price":"399 kr","badge":"Budget pick","tone":"info","image":"https://cdn.quickbutik.com/images/44586L/products/6acf2d7b70f58.jpeg","url":"https://haika.se/tofflor/astrid-mjka-farskinnstofflor-dam-slip-in-chestnut","text":"Chestnut suede, fluffy wool edging and a cushioned footbed in genuine sheepskin."},
              {"title":"HAIKA Sandefjord · Brown","subtitle":"Haika · EU 36 and 37 listed","price":"399 kr","badge":"Both sizes","tone":"success","image":"https://cdn.quickbutik.com/images/44586L/products/699470cc20668.jpeg","url":"https://haika.se/tofflor/sandefjord-haika-farskinnstofflor-slip-in-brown","text":"Classic closed-toe slip-on with soft sheepskin lining and a lightweight grippy sole."}
            ]}
          ]}}
        ]
        ```
        """#

    static let partyListBlock = """
        [
          {"version": "v0.9", "createSurface": {"surfaceId": "party-list", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
          {"version": "v0.9", "updateComponents": {"surfaceId": "party-list", "components": [
            {"id": "root", "component": "Card", "child": "body"},
            {"id": "body", "component": "Column", "children": ["header", "table"]},
            {"id": "header", "component": "Header", "title": "Inköpslista till festen", "subtitle": "10 drycker · ICA Kvantum", "symbol": "cart", "tone": "success"},
            {"id": "table", "component": "Table", "columns": ["Köp", "Dryck", "Sektion", "Hylla"],
              "rows": [["6 st", "Coca-Cola Zero 1,5 l", "Läsk och vatten", "Gång 7, nedre hyllan"], ["4 st", "Loka Citron 1,5 l", "Läsk och vatten", "Gång 7, mitten"], ["3 st", "Alkoholfritt mousserande vin, torrt, 75 cl", "Alkoholfritt", "Gång 8, översta hyllan"], ["2 st", "Apelsinjuice utan fruktkött 1 l", "Mejeri och juice", "Kyldisken, vänster"], ["2 st", "Äppelmust 1 l", "Mejeri och juice", "Kyldisken, vänster"], ["24 st", "Lättöl 33 cl", "Öl och cider", "Gång 9, pall vid kassan"], ["12 st", "Päroncider alkoholfri 33 cl", "Öl och cider", "Gång 9, mitten"], ["3 st", "Tonic water 1 l", "Mixers", "Gång 8, nedre hyllan"], ["2 st", "Ginger beer 4-pack", "Mixers", "Gång 8, mitten"], ["4 påsar", "Isbitar 2 kg", "Frys", "Frysdisken vid ingången, bredvid blommorna"]]}
          ]}}
        ]
        """

    static let flightsBlock = """
        [
          {"version": "v0.9", "createSurface": {"surfaceId": "flights-bodo", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
          {"version": "v0.9", "updateComponents": {"surfaceId": "flights-bodo", "components": [
            {"id": "root", "component": "Card", "child": "body"},
            {"id": "body", "component": "Column", "children": ["header", "badges", "table", "facts"]},
            {"id": "header", "component": "Header", "title": "Weekend flights to Bodø", "subtitle": "ARN → BOO · 1 adult", "symbol": "airplane", "tone": "info"},
            {"id": "badges", "component": "Row", "children": ["direct", "cheapest"]},
            {"id": "direct", "component": "Badge", "text": "All direct", "tone": "success", "symbol": "checkmark"},
            {"id": "cheapest", "component": "Badge", "text": "Widerøe cheapest", "tone": "info"},
            {"id": "table", "component": "Table", "columns": ["Flight", "Departs", "Duration", "Price"],
              "rows": [["SK 4112", "Fri 17:05", "1 h 35 min", "1 890 kr"], ["DY 340", "Fri 19:40", "1 h 40 min", "1 640 kr"], ["WF 811", "Sat 07:15", "1 h 50 min", "1 420 kr"]]},
            {"id": "facts", "component": "KeyValue", "items": [{"key": "Cheapest", "value": "WF 811", "symbol": "tag"}, {"key": "Fastest", "value": "SK 4112", "symbol": "hare"}]}
          ]}}
        ]
        """

    private static let recipeReply = #"""
        **Pancakes:** Whisk flour, baking powder, sugar and salt with milk, an egg and melted butter, then cook small portions in a lightly buttered pan over medium heat until golden on both sides.

        ```a2ui
        [
          {"version":"v0.9","createSurface":{"surfaceId":"pancakes-checklist","catalogId":"https://crew.gustaf.dev/catalogs/crew/v1.json"}},
          {"version":"v0.9","updateDataModel":{"surfaceId":"pancakes-checklist","value":{"ingredients":[{"name":"1 cup all-purpose flour","done":true},{"name":"2 teaspoons baking powder","done":true},{"name":"1 tablespoon sugar","done":false},{"name":"¼ teaspoon salt","done":false},{"name":"¾ cup milk, plus more if needed","done":false},{"name":"1 large egg","done":false},{"name":"2 tablespoons melted butter","done":false}]}}},
          {"version":"v0.9","updateComponents":{"surfaceId":"pancakes-checklist","components":[
            {"id":"root","component":"Card","child":"body"},
            {"id":"body","component":"Column","children":["header","badges","ingredients-title","ingredients","method-title","method"]},
            {"id":"header","component":"Header","title":"Fluffy Pancakes","subtitle":"About 8 small pancakes · 20 min","symbol":"frying.pan.fill","tone":"warning"},
            {"id":"badges","component":"Row","children":["easy","veg"]},
            {"id":"easy","component":"Badge","text":"Easy","tone":"success"},
            {"id":"veg","component":"Badge","text":"Vegetarian","tone":"neutral","symbol":"leaf"},
            {"id":"ingredients-title","component":"Text","text":"Ingredients","variant":"h4"},
            {"id":"ingredients","component":"Column","children":{"componentId":"ingredient","path":"/ingredients"}},
            {"id":"ingredient","component":"CheckBox","label":{"path":"name"},"value":{"path":"done"}},
            {"id":"method-title","component":"Text","text":"Method","variant":"h4"},
            {"id":"method","component":"Steps","items":["Mix the flour, baking powder, sugar and salt in a bowl.","Whisk the milk, egg and cooled melted butter, then fold into the dry ingredients until just combined; a few lumps are fine.","Heat a lightly buttered pan over medium heat and pour in about ¼ cup of batter per pancake.","Flip when bubbles form and the edges look set, about 2 minutes, then cook 1–2 minutes more."]}
          ]}}
        ]
        ```
        """#

    private static let componentsReply = #"""
        Three days is enough for the main sights, and Saturday is the one to keep clear for the hike.

        ```a2ui
        [
          {"version":"v0.9","createSurface":{"surfaceId":"lofoten-weekend","catalogId":"https://crew.gustaf.dev/catalogs/crew/v1.json"}},
          {"version":"v0.9","updateComponents":{"surfaceId":"lofoten-weekend","components":[
            {"id":"root","component":"Column","children":["header","go","save","numbers","days","photos"]},
            {"id":"header","component":"Header","title":"Lofoten in three days","subtitle":"Fri to Sun","symbol":"airplane","tone":"info"},
            {"id":"numbers","component":"Stat","items":[{"label":"Flights","value":"1 480 kr","delta":"-220 kr vs last week","tone":"success","symbol":"airplane"},{"label":"Driving","value":"186 km","symbol":"car"},{"label":"Daylight","value":"5 h 40 min","delta":"-12 min a day","tone":"warning","symbol":"sun.max"}]},
            {"id":"days","component":"Timeline","items":[
              {"time":"Fri 17:40","title":"Land in Leknes","detail":"Pick up the rental car","symbol":"airplane.arrival"},
              {"time":"Sat 10:00","title":"Hike Reinebringen","detail":"1 h up, bring spikes","symbol":"figure.hiking","tone":"success","done":true},
              {"time":"Sun 14:30","title":"Fly home","symbol":"airplane.departure"}
            ]},
            {"id":"photos","component":"Gallery","style":"grid","items":[
              {"url":"https://picsum.photos/id/1015/600/600.jpg","caption":"Reine"},
              {"url":"https://picsum.photos/id/1018/600/600.jpg","caption":"Hamnøy"},
              {"url":"https://picsum.photos/id/1039/600/600.jpg","caption":"Haukland"}
            ]},
            {"id":"go","component":"Directions","name":"Reinebringen trailhead","latitude":67.9327,"longitude":13.0884,"mode":"driving"},
            {"id":"save","component":"AddToCalendar","title":"Hike Reinebringen","start":"2026-12-05T10:00:00+01:00","end":"2026-12-05T13:00:00+01:00","location":"Reine, Lofoten"}
          ]}}
        ]
        ```
        """#

    private static let weatherReply = #"""
        Stockholm’s last seven complete days (**7–13 October 2026**) were warmest on 8 October at **14°C**, while 9 October was wettest with **32.2 mm** of precipitation. Source: [Open-Meteo historical weather](https://archive-api.open-meteo.com/v1/archive?latitude=59.3293&longitude=18.0686&start_date=2026-10-07&end_date=2026-10-13&daily=temperature_2m_max,temperature_2m_min,precipitation_sum&timezone=Europe%2FStockholm).

        ```a2ui
        [
          {"version":"v0.9","createSurface":{"surfaceId":"stockholm-weather-oct7-13","catalogId":"https://crew.gustaf.dev/catalogs/crew/v1.json"}},
          {"version":"v0.9","updateComponents":{"surfaceId":"stockholm-weather-oct7-13","components":[
            {"id":"root","component":"Column","children":["header","temperature","rain-title","rain","source"]},
            {"id":"header","component":"Header","title":"Stockholm weather","subtitle":"7–13 October 2026 · Stockholm local time","symbol":"cloud.sun.fill","tone":"info"},
            {"id":"temperature","component":"Chart","kind":"line","unit":"°C","labels":["7 Oct","8 Oct","9 Oct","10 Oct","11 Oct","12 Oct","13 Oct"],"series":[{"name":"Daily high","values":[13.2,14.0,11.9,7.3,8.4,8.7,9.0]},{"name":"Daily low","values":[7.6,8.3,6.5,4.0,6.9,5.8,4.8]}]},
            {"id":"rain-title","component":"Text","text":"Daily precipitation","variant":"h4"},
            {"id":"rain","component":"Chart","kind":"bar","unit":"mm","labels":["7 Oct","8 Oct","9 Oct","10 Oct","11 Oct","12 Oct","13 Oct"],"values":[0,5.9,32.2,5.4,10.7,9.5,0]},
            {"id":"source","component":"Text","text":"Source: Open-Meteo historical gridded weather data for Stockholm; not a single weather station.","variant":"caption"}
          ]}}
        ]
        ```
        """#

    private static let coffeeReply = #"""
        My shortlist: **Drop Coffee** for single-origin filter coffee, **Johan & Nyström** for specialty coffee near Mariatorget, and **Pascal** for coffee with excellent pastries. Sources: [Stockholm coffee guide](https://www.stockholm-spirit.com/guides/stockholm-coffee-third-wave/), [Pascal recommendations](https://worldofmouth.app/restaurants/cafe--bageri-pascal); map locations verified with OpenStreetMap.

        ```a2ui
        [
          {"version":"v0.9","createSurface":{"surfaceId":"sodermalm-coffee-picks","catalogId":"https://crew.gustaf.dev/catalogs/crew/v1.json"}},
          {"version":"v0.9","updateComponents":{"surfaceId":"sodermalm-coffee-picks","components":[
            {"id":"root","component":"Card","child":"body"},
            {"id":"body","component":"Column","children":["header","map","places","note"]},
            {"id":"header","component":"Header","title":"Coffee on Södermalm","subtitle":"Three specialty-coffee picks","symbol":"cup.and.saucer.fill","tone":"info"},
            {"id":"map","component":"Map","markers":[
              {"title":"Drop Coffee","latitude":59.3169067,"longitude":18.0628136},
              {"title":"Johan & Nyström","latitude":59.3164328,"longitude":18.0638898},
              {"title":"Pascal Café & Bakery","latitude":59.3120889,"longitude":18.0789422}
            ]},
            {"id":"places","component":"KeyValue","items":[
              {"key":"Drop Coffee","value":"Wollmar Yxkullsgatan 10 · My first pick for single-origin filter coffee."},
              {"key":"Johan & Nyström","value":"Swedenborgsgatan 7 · Specialty roaster and coffee bar, around the corner from Drop."},
              {"key":"Pascal Café & Bakery","value":"Skånegatan 76 · Go for specialty coffee with a cinnamon bun or croissant."}
            ]},
            {"id":"note","component":"Text","text":"Check opening hours before heading out. Pins use OpenStreetMap; Johan & Nyström is pinned to its street address.","variant":"caption"}
          ]}}
        ]
        ```
        """#

    static func productTurns(_ now: Date, count: Int) -> [Turn] {
        (0..<count).map { index in
            let start = now.addingTimeInterval(Double(index - count) * 600)
            return Turn(
                id: "p\(index)", prompt: Prompt(text: "Find a warm wool blanket under 900 kr", sentAt: start),
                reply: productReply.replacingOccurrences(of: "SURFACE", with: "blankets-\(index)"),
                status: .complete, startedAt: start, finishedAt: start.addingTimeInterval(40)
            )
        }
    }

    private static let productReply = #"""
        Three blankets fit the budget. Prices include shipping, and all three are in stock today.

        **My pick:** the **Fjäll** if warmth matters most, the **Skog** if you want something lighter for summer evenings.

        ```a2ui
        [
          {"version":"v0.9","createSurface":{"surfaceId":"SURFACE","catalogId":"https://crew.gustaf.dev/catalogs/crew/v1.json"}},
          {"version":"v0.9","updateComponents":{"surfaceId":"SURFACE","components":[
            {"id":"root","component":"Card","child":"body"},
            {"id":"body","component":"Column","children":["header","one-image","one","divider1","two-image","two","divider2","three-image","three","note"]},
            {"id":"header","component":"Header","title":"Wool blankets under 900 kr","subtitle":"Natural colours · 130 × 180 cm · shipping included","symbol":"gift","tone":"info"},
            {"id":"one-image","component":"Image","url":"https://picsum.photos/id/1062/1788/1788","description":"Fjäll blanket folded on a chair"},
            {"id":"one","component":"Text","text":"### 1. [Fjäll, Example Weavers](https://example.com/fjall) · 795 kr\n**In stock in grey and oat.** Heavy lambswool woven on an old shuttle loom, so the edges are a little uneven by design. It is the warmest of the three by a wide margin.\n\n**The trade-off:** it is dry-clean only and sheds for the first few weeks. Free returns within 30 days."},
            {"id":"divider1","component":"Divider"},
            {"id":"two-image","component":"Image","url":"https://picsum.photos/id/1025/1600/2000","description":"Skog blanket on a sofa"},
            {"id":"two","component":"Text","text":"### 2. [Skog, Example Mill](https://example.com/skog) · 640 kr\n**In stock in moss and sand.** A lighter merino weave that works on a bed in summer and on the sofa in winter. Machine washable on the wool programme.\n\nThinner than it looks in the photos, so it is not the one for a cold cabin."},
            {"id":"divider2","component":"Divider"},
            {"id":"three-image","component":"Image","url":"https://picsum.photos/id/1084/1600/2000","description":"Hav blanket with fringes"},
            {"id":"three","component":"Text","text":"### 3. [Hav, Example Studio](https://example.com/hav) · 880 kr\n**Only the blue is in stock.** Recycled wool with long fringes and a soft brushed finish. The softest of the three against the skin.\n\nReviews mention pilling after a year of daily use."},
            {"id":"note","component":"Text","variant":"caption","text":"Prices checked today. Nothing is ordered."}
          ]}}
        ]
        ```
        """#
}
