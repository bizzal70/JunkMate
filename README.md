# JunkMate

Sells your junk and repairs your gear whenever you open a vendor. An addon for World of Warcraft: Forever (client 1.60.x).

Formerly called VendorMate. It was renamed in 0.3.0 because a Retail addon called VendorMate is already on CurseForge. Type `/junkmate` now.

## What it does

Every time you open a vendor window, JunkMate:

- **sells the junk** in your bags (the gray items the game's own "Sell All Junk" button would sell), and
- **then repairs your gear**, if the vendor can and you can afford it (the junk money counts, so selling can pay for the repairs),

then tells you in chat what that earned and cost, for example:

> Sold 7 junk items for 12s 50c, then repaired for 34s.

Hold **Shift** while opening a vendor to skip both that time. On a controller, where Shift can't be held, press the key binding "Skip JunkMate at the next vendor or bank" (Key Bindings > AddOns > JunkMate) or type `/junkmate skip` beforehand: the next vendor or bank is left alone, once, and chat says so.

It also **warns you when your gear is wearing out**. While your most worn piece is below 25% durability, a line stays on screen ("Gear worn: 18% left"), with one line in chat when it first drops below. It clears once you repair. A blacksmith's hammer also pulses on JunkMate's minimap button; click it and the top of the window names the worn piece. You can drag the line to wherever you like, and set the level to 10%, 25% or 50%.

While your gear is worn it also **helps you find a repairer**: the minimap's own repair tracking is switched on (where the game has it), the worn-gear line names the nearest repairer you've used, with the distance ("Nearest repair: William MacGregor, 180 yd"; click it for a map pin), and a known repairer's tooltip says they repair. JunkMate learns each repairer when you open their shop.

Whenever you carry junk it would sell, **a gold coin shows on the minimap button**. Hover the button for what the junk is worth and the nearest vendor you've used ("Nearest vendor: Mike Miller, 120 yd"); right-click it for a map pin on them. A known vendor's tooltip says they'll buy it. While you have junk, vendors also show on the minimap: the game's own vendor tracking is switched on (food and drink, reagents, repair), and every vendor you've used gets a gold coin. JunkMate learns each vendor when you open their shop.

It also **warns you when your bags are nearly full**. Down to your last 4 slots, the minimap button shows how many are left (a yellow number) and chat says so; once the bags are full it shows a flashing red **!**. Set it to 2, 4 or 8 free slots. Only ordinary bags count, not herb, mining or other special bags.

**Makes room for loot.** When something won't fit in your bags, JunkMate first **restacks** them, putting partial stacks together, which loses nothing. If that doesn't free a slot, a small window offers to destroy the cheapest thing you don't need, so the loot fits:

> Destroy [Broken Fang] (worth 5c)? To make room for [Green Bracers].

The window opens on the left of the screen, above the chat, so it never covers the middle; drag it wherever you like. During a fight it stays hidden and comes back once the fight is over, except for **quest items**: if one won't fit mid-fight, the window shows at once so you can grab it and run. In a fight the controller's A button can't be borrowed, so click Destroy, or set the key binding (Key Bindings > AddOns > JunkMate > "Make room: destroy the offered item").

**Nothing is ever destroyed until you press Destroy.** Then the loot is picked up for you. Press **Not this one** to see the next choice (for the rest of that loot window), or **Keep always** so JunkMate never offers that item again.

**Several things that won't fit:** once room is made, the window stays up while the loot is picked up, then moves straight on to the next item in the loot window that still won't fit ("After this: 2 more items in the loot window"). When nothing is left that needs room, it closes and says so. Closed it, or walked off? Open the corpse again and the offer comes back for whatever is still there.

- **What it offers, in order:** gray items first, then food and drink you've outgrown, then gear that isn't an upgrade for your class (wrong armor type, or a lower item level than what you wear), cheapest first.
- **What it never offers:** gear in an equipment set, gear with a special effect or resistances (Riding Gloves, a fishing hat, fire-resistance gear), bind-on-equip greens and better (worth more at the auction house), quest items, crafting materials, recipes, profession tools (skinning knife, mining pick, fishing poles, enchanting rods and so on), the hearthstone, soul shards and class reagents, keys, bags, ammo, potions and other consumables, gear that would be an upgrade, anything epic, buff food ("well fed"), and the **best food and drink you carry for your level**. So only the old stacks of apples and bread go, never what you'd actually eat.
- **Worth it or not:** it only makes room for quest items, crafting materials, anything green or better, upgrades, or loot worth more than what would go. A 1-copper pebble won't cost you anything.

**Quest rewards too:** if your bags are too full for a quest's reward, JunkMate makes room the same way, then hands the quest in for you (or tells you to talk to the quest giver again). It never chooses a reward for you.

**Opens clams and the like.** When your bags get down to the warning level, JunkMate opens clams and other "Right Click to Open" items and takes what's inside, which frees slots (nine clams become one stack of meat). Never in a fight, and never with a vendor, bank, mailbox, trade or auction window open, where opening would sell or move the item instead. Locked boxes are left alone. `/junkmate open` does it now.

JunkMate also **restacks on its own** when your bags get down to the warning level, before warning you.

**Tidies the bank.** When you open your bank, JunkMate puts the bank's partial stacks together, then tops up its partial stacks of crafting materials from your bags (15 Linen Cloth in the bank and 7 in your bags: 5 go in to make 20, and 2 stay with you), and says in chat what it did. Only crafting materials move, and only onto stacks already in the bank, so the food, potions, ammo and reagents you carry stay with you and nothing lands in an empty bank slot. Hold **Shift** while opening the bank to skip it.

**Keep what you like.** The Keep page (in the options, or `/junkmate keep`) shows your bags and your bank as icons, the bank as JunkMate last saw it. Press one and JunkMate never sells, mails or destroys it, grays included; press again to stop. A padlock marks what you keep in your bags and the bank. It counts on all your characters. What you sell by hand is up to you.

**Always sell what you name.** Some things you never want to carry, like a white trade good you don't use or a food you keep looting. Type `/junkmate sell` and shift-click the item into chat (or type its name), and JunkMate sells it at every vendor along with the grays, white or not. Chat names what was sold from your list ("Sold from your always-sell list: Linen Cloth x20 (2s 60c)"), its tooltip says "JunkMate: always sold at vendors", and it's among the first things offered when loot won't fit. The same command again takes it off. In the options, the **Always sell** row opens the list: each item has a Take off button, and **Add from your bags** lists what you carry to pick from (the controller's D-pad moves between them, B closes). An item is on the always-sell list or the keep list, never both: adding it to one takes it off the other, and chat says so. Never sold: items a vendor won't buy (chat says so once), anything a quest still needs, and Scarce items. Holding Shift (or the skip key binding) skips it, like the rest.

**Sells more than junk, if you want.** Tick "Also sell outgrown food, unusable gear" in the options (it starts off) and at a vendor, after the gray items, JunkMate also sells food and drink you've outgrown and gear your class can't use (at most 12 a visit, so everything can still be bought back). Gear you can wear but isn't an upgrade is never sold.

**Tooltips say what JunkMate does with an item.** Hover anything in your bags to see whether JunkMate leaves it alone and why ("JunkMate won't sell this: in an equipment set"), or where it stands ("JunkMate: sold at vendors; 1st to go if your bags fill").

**Vendor prices on tooltips:** hover over any item to see what it sells for at a vendor, and for a stack what the whole stack is worth ("Vendor: 13c each, 20 for 2s 60c"). Items a vendor will not buy say so. Handy for deciding what to vendor, auction or mail to your bank alt. Forever's own tooltip already shows the sell price of the whole stack; there JunkMate adds only what one is worth ("Sell price each: 3c"), for stacks.

**Auction prices on tooltips:** under the vendor price, an "Auction" line with how old the price is on the left and the lowest buyout each (and what your stack would fetch) on the right, so you can tell at a glance whether to vendor, auction, craft with or disenchant something. When one choice clearly pays most, a short green "Best:" line says which (for example "Best: sell to a vendor"). The prices come from the auction house itself: when you open it, JunkMate reads every listing (the game allows that once every 15 minutes) and keeps the lowest price per item for your realm and faction (and for each random ending, like "of the Bear"); your searches there update prices too. Visit the auction house now and then to keep them fresh. **With Auctionator installed, JunkMate stands aside:** it reads nothing at the auction house (Auctionator's Full Scan does that), shows no auction or disenchant lines of its own (Auctionator has them), and uses Auctionator's prices for its "Best:" line.

**Tidy up:** at the bank, a plan beside it shows what should go where, your reagent bag included (nothing in that is ever sold to a vendor): crafting materials your own professions use and recipes to the bank; materials an alt needs into your bags (a mailbox panel then fills the mail to them); and what to sell (auction house, disenchant, vendor) out of the bank into your bags. Nothing moves until you press Tidy now, and any line can be left out. JunkMate learns every character's professions, and which materials each profession uses from its recipes, so tooltips say who needs a material. `/junkmate tidy` shows it any time the bank is open. Its to-do list names the items in each job, and **colored borders** mark them in your bags and bank: blue to mail an alt, teal for the auction house, red for a vendor, purple to disenchant, green into the bank. Anything JunkMate isn't sure about (a material no recipe it has read uses, or only a guess from what kind of material it is) is kept, and the to-do list says how to settle it ("Open the Alchemy window once on your alchemist"). Every "sell it" decision is checked again before anything is sold or listed: once an alt needs it, or you keep it, it's off.

**Tidy up's to-do list, anywhere:** a note icon on the minimap shows how many things Tidy up has for you to do; hover it for the list, click it to keep the list on screen. JunkMate remembers your bank each time it's open, so the list stays right away from the bank and updates itself as you mail, sell, log in on other characters or open profession windows. `/junkmate tidy icon` switches the icon off or on; `/junkmate forget <name>` removes a character you no longer have.

**To sell here:** at the auction house and at a vendor, a small JunkMate panel lists what Tidy up says to sell there. At the auction house, Sell picks it up: click the sell slot and post it; at a vendor, Sell sells it and Keep keeps it for good. Drag any of these panels to move it; `/junkmate panels reset` puts them back.

**Straight to your bank:** talking to a banker opens the bank at once, without the "deposit box" chat. A banker with anything else to say shows the chat as usual, and holding Shift always does. With [BagMate](https://www.curseforge.com/wow/addons/bagmate) installed, this is BagMate's setting (Options > AddOns > BagMate), so the two can't undo each other.

**Low on ammo:** with a bow, crossbow or gun, once your arrows or bullets drop below 200, an arrow or bullet shows on the minimap button (red and pulsing below 50), a line on screen says how many are left, and a map pin goes on the nearest vendor JunkMate knows who sells your kind (it learns them when you open their shop). Restock and it all goes away. `/junkmate ammo` turns it off; `/junkmate ammo 300` sets the level.

**Disenchant values on tooltips:** green, blue and purple weapons and armor also get a "Disenchant" line: the main material on the left ("mostly Strange Dust"; hold Shift for every material and how many) and roughly what that's worth at the auction house on the right. The "Best:" line weighs a vendor, the auction house (after its 5% cut) and disenchanting, and says "(needs an enchanter)" when your character can't disenchant; soulbound items aren't offered the auction house. The materials follow the classic disenchanting table, so treat the worth as a guide: it averages over the chances, and stays blank until the materials have auction prices.

## How to use

A short page with the few things to know: what happens at a vendor, at your bank, at a mailbox and when your bags are full, and how to keep something. It shows once by itself the first time a new player opens the options. After that it's **How to use** at the top of the options, or `/junkmate how`. It names what's switched off, and with a single character it leaves out the mail.

## Options

Type `/junkmate` (or `/jmate`) to open the options, click JunkMate's minimap button (drag it to move it), use the addon's entry in the minimap's addon list, or open the game's Options > AddOns > JunkMate. The window opens where you last put it. The top of the window always shows your gear's condition and your bags' free slots. Hover a row (or move the controller's cursor onto it) for a one-line tip on what it does. The ammo row shows only for hunters, warriors and rogues.

| Setting | Command |
|---|---|
| Sell junk when a vendor opens | `/junkmate junk` |
| Repair when a vendor who can opens | `/junkmate repair` |
| Say in chat what was sold and repaired | `/junkmate report` |
| Warn on screen when gear is wearing out | `/junkmate worn` |
| Warn when your bags are nearly full | `/junkmate bags` |
| Vendor prices on item tooltips | `/junkmate price` |
| Auction prices on item tooltips | `/junkmate auction` |
| Read the open auction house's prices now | `/junkmate scan` |
| Disenchant values on item tooltips | `/junkmate disenchant` |
| Show the minimap button | `/junkmate button` |
| Offer to make room when loot won't fit | (options window) |
| Restack when bags get nearly full | (options window) |
| Restack the bank when it opens | (options window), or `/junkmate bank` to run it now |
| Show the Tidy up window at the bank | `/junkmate tidy on` / `off`; `/junkmate tidy` opens it now |
| Color the borders of Tidy up's items | `/junkmate tidy borders` (`/junkmate tidy borders check` says what it can see) |
| Bankers open the bank straight away | `/junkmate banker` (set in BagMate when it's installed) |
| Show the click-to-open line for clams | `/junkmate open banner` |
| Price what I put up (without AuctionMate) | `/junkmate autoprice` |
| Warn when ammo runs low (hunters, warriors and rogues) | `/junkmate ammo` (`/junkmate ammo 300` sets the level) |
| Also sell outgrown food and gear you can't use | (options window) |
| Always sell: the items you named | `/junkmate sell <item>` adds or takes off one; `/junkmate sell` opens the list, `/junkmate sell list` names them in chat, `/junkmate sell clear` empties it |
| Say on tooltips what JunkMate does with an item | (options window) |

`/junkmate help` lists the everyday commands; `/junkmate help all` lists every one.

Also: `/junkmate room` (make room now, without loot), `/junkmate restack` (restack now), `/junkmate keep` (the Keep page; `/junkmate keep list` says it in chat, `/junkmate keep clear` empties it) and `/junkmate destroyed` (what was destroyed this session).

## Good to know

- Only junk is sold: gray items, plus what you've put on your always-sell list (and outgrown food and unusable gear, if you tick that). Nothing else white or better is ever sold.
- A destroyed item is gone for good. That is why JunkMate never destroys anything without you pressing the button, and says in chat what went.
- A mistaken sale can be bought back from the vendor's Buyback tab, as usual.
- Repairs are paid from your own money, never a guild bank.

## Controller

With the game's controller menus on, a line under the window says what each button does right now, with pictures that match your controller (Xbox, PlayStation or Nintendo). This page uses the Xbox names: on a PlayStation controller A is Cross, B is Circle, X is Square and Y is Triangle, and on a Nintendo one A and B, and X and Y, are the other way around.

With a game controller, the **B** button closes the JunkMate window, like the X and Escape do. In the make-room window, **Y** destroys, the **right shoulder** shows the next choice and the **left shoulder** keeps the item always, so A and X keep their jobs in the loot window. Once room is made the window stays on screen, with those buttons, while it moves on to the next item that won't fit. The Always sell window (from the options' Always sell row) is all buttons: the D-pad moves between Take off, Add and the page buttons. While a window is open, B closes it; once it is closed, B goes back to whatever you have it set to. When a fight starts, B goes straight back to its usual job, even with the window open.

A window that opens by itself, or is still open after a fight, leaves your controller's buttons alone until you've let go of them for a moment.

With a controller, tooltips keep off the window: beside it where there is room. Where there isn't, the button hints say **X Details**; X shows the tooltip under or over the row you're on, and X again puts it away.

## Other languages

JunkMate works in any language, apart from two things that stay English-only for now:

- **Learning vendors by hovering over or targeting them.** Opening a vendor's shop still teaches JunkMate about them in any language.
- **Offering and selling food and drink you've outgrown.** On other languages it is left alone and never sold, so nothing is lost.

## Found a bug?

If something goes wrong, JunkMate notes the Lua error and says so in chat once. Type `/junkmate errors` to see what it noted, or `/junkmate errors copy` to open it ready to copy (Ctrl+C), then paste it into a comment on the addon's CurseForge page or an [issue on GitHub](https://github.com/bizzal70/JunkMate/issues). Read it first: it can name items or characters. `/junkmate errors clear` empties the log.

## More from this author

Other small addons for World of Warcraft: Forever, all free:

- **[Bizzal's Forever Toolkit](https://www.curseforge.com/wow/addons/bizzals-forever-toolkit)** installs all of these at once with the CurseForge app, and shows in one window which you have, what each adds to the others, and when one needs updating.
- **[MailMate Forever](https://www.curseforge.com/wow/addons/mailmate-forever)** gives you a clean mail window: take everything in a press, and send to your own characters in a press.
- **[BagMate](https://www.curseforge.com/wow/addons/bagmate)** gives you a clean bank window and clean bags: move things in a press, put materials in all at once, and see what each of your characters keeps. Gear your SecondOpinion plan wants gets its own group.
- **[GatherLog](https://www.curseforge.com/wow/addons/gatherlog)** remembers ore, herbs, fishing pools, skinning spots, chests and rares across all your characters, and guides you back to the best spots.
- **[MouseTip](https://www.curseforge.com/wow/addons/mousetip)** shows tooltips at your mouse cursor, or in a corner of the screen when you use a controller.
- **[AltGlance](https://www.curseforge.com/wow/addons/altglance)** shows all your characters at a glance: level, gold, rested and where you left them, with a profession planner that says what to send to whom.
- **[SwiftQuest](https://www.curseforge.com/wow/addons/swiftquest)** accepts quests and hands them in as soon as you talk to the quest giver, without ever choosing a reward for you, and points out which reward is an upgrade.
- **[SessionRecap](https://www.curseforge.com/wow/addons/sessionrecap)** keeps a running tally of your play session: gold, experience per hour, quests, gathering and loot.
- **[MacroKit](https://www.curseforge.com/wow/addons/macrokit)** adds ready-made macros for your class and spec, for all nine classes, and never overwrites your own.
- **[ZoomPad](https://www.curseforge.com/wow/addons/zoompad)** puts big + and - buttons on screen that zoom the camera, made for handheld touchscreens like the Legion Go and Steam Deck.
- **[GamepadMacros](https://www.curseforge.com/wow/addons/gamepadmacros)** adds ready-made macros for controller players, on a PC or a handheld like the Legion Go or Steam Deck: heal yourself, use a quest item, eat and drink, save and wear gear, leave a group, emotes.
- **[FDR - Flight Data Recorder](https://www.curseforge.com/wow/addons/fdr-flight-data-recorder)** times every flight-master flight and counts your next one down to landing.
- **[AuctionMate](https://www.curseforge.com/wow/addons/auctionmate)** gives you a clean auction house window: what to price things at, shopping lists, and which of your auctions are undercut. With SecondOpinion, its Upgrades tab shows the gear for sale that your AI picked.
- **[TalentMate](https://www.curseforge.com/wow/addons/talentmate)** picks a leveling talent build for your class and the tree you want, from Forever community guides, and says which talent to take with each new point, and why.
- **[SecondOpinion](https://www.curseforge.com/wow/addons/secondopinion)** records your fights, shows what to fix first with the evidence, and writes a report your own AI (Claude, ChatGPT, any chat) can coach you from. Its plan picks your gear: first at the auction house with AuctionMate, and grouped first in your bags with BagMate.
- **[RangeShade](https://www.curseforge.com/wow/addons/rangeshade)** shades action buttons red when your target is out of range, and flashes them when they're ready again.
- **[CooldownMate](https://www.curseforge.com/wow/addons/cooldownmate)** shows only your abilities on cooldown, in one bar you can drag anywhere, with a countdown, and your missing buffs above it. It works with macros and in fights.

## Installing

Install it from [CurseForge](https://www.curseforge.com/wow/addons/junkmate) with the CurseForge app, or by hand: copy this folder into `World of Warcraft\_forever_\Interface\AddOns\` as `JunkMate`, restart the game, and enable JunkMate on the character select screen.

## Developing

- `tools\Link-Addon.ps1` links this folder into the game's AddOns folder, so edits are live after `/reload`.
- `python tests/run.py` runs the tests (`pip install lupa` once). They run the addon in real Lua 5.1 against a fake of the game's API.
- `tools\Publish.ps1 -Message "..."` runs the tests and pushes to GitHub. GitHub runs the tests again on every push.

## Releasing

`tools\Publish.ps1 -Message "Release x.y.z" -Tag vx.y.z` publishes and tags. The tag makes GitHub package the addon and attach the zip to a GitHub release.

To also upload to CurseForge and Wago, two things are needed once:

1. Create the project on each site, then add its ID to `JunkMate.toc`:
   `## X-Curse-Project-ID: 123456` and `## X-Wago-ID: abc123`.
2. Create an upload token on each site and add it to this repository's secrets (Settings, Secrets and variables, Actions) as `CF_API_KEY` and `WAGO_API_TOKEN`.

Before each release: raise `## Version:` in `JunkMate.toc` and add the version to `CHANGELOG.md`.

## License

MIT. See `LICENSE`.
