# JunkMate

## 0.59.0

- **Upgrades in your bags and bank now have a green arrow** in the top left corner, instead of the small green +. It's bigger and easier to spot. It needs SwiftQuest, which judges what's an upgrade for you.

## 0.58.3

- **Fixed: some auction prices could be far too high,** such as Linen Cloth at 25 gold. JunkMate could read the auction house before the game had sent the whole list, miss the cheap ones and keep an overpriced one. It now waits until the list is complete.
- When a read still finds less than half of what it usually does, prices seen in the last week are no longer raised by it. Three such reads in a row and it takes the auction house to be that empty.
- If your last read was one of those, its prices are forgotten once. Open the auction house and wait for "Auction prices read" to fill them in again.

## 0.58.2

- **Easier to find in the game's addon list:** it now sits under one heading with the other addons, Bizzal's Forever Toolkit.

## 0.58.1

- **Tidy up with a controller: who crafts what stands on the page.** It was only in a tooltip a controller couldn't reach.
- **With a controller, no more hints it can't follow.** Options that say "Hold Shift" or "Hover it" for a mouse now say what to do with a controller instead.
- The page with errors for a bug report says when something takes a keyboard, and that a screenshot of it helps just as much.
- "How to use" has a solid background, so nothing shows through.

## 0.58.0

- **New: How to use.** One short page says what JunkMate does at a vendor, at your bank, at a mailbox and when your bags are full, and how to keep something. New players see it once, the first time they open the options. Everyone can open it with **How to use** at the top of the options, or `/junkmate how`.
- **Your controller's own button names everywhere:** PlayStation and Nintendo controllers get their own button names in JunkMate's texts.
- New file: needs a full restart of the game (not just /reload).

## 0.57.1

- **Materials no longer go to a character who can't use them.** Copper Ore was offered to a character for First Aid. If you opened one profession right after another, JunkMate could note the first one's recipes under the second one's name, and it never forgot. Now it checks whose recipes they are, and every full look at a profession corrects older mistakes. What it learned before is cleaned up once, by itself.
- **Ore counts as needed when the bars are.** If a miner of yours needs copper bars, copper ore is kept for smelting, also when smelting it no longer teaches them anything.
- **Materials aren't mailed too early.** JunkMate now knows the lowest skill at which every material of every profession is used (984 of them). A character who can't use one yet isn't offered it in the mail; the tooltip says from which skill they can.
- The leveling guide was checked against every recipe: 28 materials stay useful longer than it said (Silver Bar for Blacksmithing up to 275, for example).
- Someone else's profession opened from a link is no longer taken for your own.

## 0.57.0

- **A picture on each of Tidy up's borders,** so you don't have to tell the colors apart: a chest for the bank, an envelope to mail to an alt, a gavel for the auction house, a coin for a vendor, a sparkle to disenchant. It sits in the item's bottom left corner, and the to-do list shows the same pictures.
- Items in your reagent bag get their border and picture too.
- **The mailbox list now agrees with the borders.** Materials another character can only use for recipes they haven't learned yet stay with you; the list used to offer them anyway. If one character can use something now and another only later, it goes to the one who can use it now.
- American spelling throughout. `/junkmate grays` and `/junkmate greys` both work.
- New files: needs a full restart of the game (not just /reload).

## 0.56.1

- **Tidy up now looks in your reagent bag too.** Materials your professions use go from there to the bank, and ones another character needs are on the to-do list.
- **At the mailbox and the auction house,** JunkMate's lists now include what is in your reagent bag. Before, a material Tidy up took out of the bank could land there and be missed.
- Nothing in the reagent bag is ever sold to a vendor, even if it's on your always-sell list.

## 0.56.0

- **Keep page (new):** choose what JunkMate never sells, mails or destroys, grays included. Your bags and your bank show as icons, the bank even when you are away from it: press one to keep it, press again to stop. Works with a mouse or a controller.
- **A padlock on what you keep,** in your bags and the bank, so you can see it at a glance. BagMate 1.6.2 shows it in its bank window too.
- **Find it** in the options, under At a vendor, or type `/junkmate keep`. It's the same keep list as before, so what you already keep is there, and you can now take one item off without emptying the list. `/junkmate keep list` still says it in chat.
- **Gray crafting materials in your reagent bag** are left alone when the other grays are sold.
- Items you keep are no longer put on mails to your other characters by Tidy up.
- New file: needs a full restart of the game (not just /reload).

## 0.55.1

- **Deleted characters go by themselves.** The game is asked who is on your account, so nothing is kept for somebody you deleted, and Tidy up doesn't ask you to log in on them. It works without AltGlance. What was saved about them, their bank included, is erased. `/junkmate forget` still works too.
- New file: needs a full restart of the game (not just /reload).

## 0.55.0

- **A window that opens by itself no longer grabs your controller.** The "Make room?" window, the Tidy up plan at the bank and the "to sell here" list at a vendor now leave your buttons alone until you've let go of them for a moment. A press meant for something else can't destroy or sell anything. The "Make room?" window says so while it waits.
- **After a fight too:** a window that is still open, or comes back, waits until your thumbs have stopped.
- **A window you can't see holds no buttons,** for example while the whole screen is hidden.

## 0.54.0

- **Each random ending has its own auction price.** An Oak Mallet "of Magic" and one "of the Bear" are different things, but shared one price: the lowest of any. Now the full read of the auction house, and looking at an item's listings, keep a price for each.
- **Only seen in another version?** The tooltip says "other versions" and "from" that price, JunkMate no longer decides or advises by it, and no "Best:" line guesses for that one.
- **The reason JunkMate gives for keeping something follows new prices at once.** It could still go by the old price until your bags changed.
- Prices you already have are kept, as the lowest of any version. With Auctionator installed, nothing changes: its prices are used as before.

## 0.53.1

- **No selling advice on things you're buying.** In AuctionMate's window (1.15.0 or newer), the "Best: sell at..." line stays off the Buy, Shopping lists and Upgrades tabs. It still shows on Sell, in your bags and everywhere else.

## 0.53.0

- **With a controller, tooltips no longer cover the window.** With room beside the window, the tooltip sits there. With no room, as on a handheld, the list stays clear and the line of button hints says **X Details**: X shows the tooltip under or over the row you're on, and keeps showing it as you move. X again puts it away. X keeps its usual job when there is nothing to show.
- **The game's "Equipped" tooltip no longer lies on top of the window** unless you hold Shift or asked for details with X.

## 0.52.0

- **With a controller, a line under the window says what each button does right now,** and changes as you move. The pictures match your controller: Cross and Circle on PlayStation, A and B on Xbox, Nintendo's own letters. They only show while the game's controller cursor is on the window.
- "Make room in your bags" shows the same pictures for its buttons.
- New file: needs a full restart of the game (not just /reload).

## 0.51.3

- Crafting materials are never sold as junk any more, gray ones like Ruined Leather Scraps included. The vendor sales of unused materials from 0.51.0 are gone too: materials none of your characters uses are still offered for the auction house when it pays more, and otherwise kept. Anything an older version marked to sell is kept.
- Every gray item is sold at the vendor now, with the game's own sell-all, even when the auction house might pay more. Only crafting materials, quest items and your keep list are held back.

## 0.51.2

- Disenchant prices on tooltips now use Forever's own table (Wowhead Forever): each step comes 5 item levels later than in the original game, so green armor of 16-20 shows 2-3 Strange Dust, not 4-6. Green weapons of 21-30 show Greater Magic Essence, and blue gear below 21 shows what green gear gives.

## 0.51.1

- Fixed: a character no longer sells what it gathers itself as "unused". A skinner keeps its leather and hides, a miner its ore and stone, and an herbalist its herbs, even when none of your characters on that side crafts with them. They are kept for the auction house or for mailing on. (A Horde skinner with no Horde leatherworker had its leather sold to a vendor.)

## 0.51.0

- A vendor visit now sells everything JunkMate marks to sell, not just the first 12. The vendor's Buyback tab still keeps the last 12.
- Crafting materials with a Vendor border are sold at vendors too: none of your characters uses them, and the auction house pays no more than a vendor. Before, they were only sold after a Tidy up at the bank.
- The junk count on the minimap button and the junk line include those materials.

## 0.50.6

- **B, A, X and Y no longer stop working after you close a window by touching the screen.** Back on the controller, the closed window still held them.
- Options: four lines were too long and ran into the next column or past the edge. They're shorter now.

## 0.50.5

- The message after selling counts items, as "junk to sell" does: two teeth in one stack are 2 items sold, not 1.

## 0.50.4

- Shares its auction prices with the author's other addons, so they can show what something is worth.

## 0.50.3

- "Junk to sell" counts items, not bag slots: two teeth in one stack are 2 items, not 1.

## 0.50.2

- Make room: the window grows with its words, so the reason and what's next no longer run under the buttons, and the controller hint fits.
- Make room: opens beside the quest window, not over the rewards you're choosing from.
- "X is worth less than X" now says how many: one feather against a stack of five.
- The options say teal for auction house items, as the borders are since 0.50.1.

## 0.50.1

- "Your bags are full, and nothing in them is something JunkMate would throw away" is said once, until what's in your bags changes, not for every corpse.
- Auction house items have a teal border, not gold: gold looked the same as the game's quest border.
- The minimap button's tooltip goes away when you press the button, so it no longer covers the window it opens (seen with a controller).

## 0.50.0

- **Always sell what you name:** `/junkmate sell` and shift-click an item into chat (or type its name), and it's sold at every vendor with your grays, even when it isn't gray: a white trade good you never use, a food you keep looting. Chat names what went ("Sold from your always-sell list: Linen Cloth x20 (2s 60c)"), and its tooltip says "JunkMate: always sold at vendors". The same command again takes it off.
- **The list is in the options:** the new Always sell row opens it. Each item has a Take off button, and Add from your bags lists what you carry to pick from. On a controller the D-pad moves between them and B goes back to the options.
- An item is on the always-sell list or the keep list, never both: adding it to one takes it off the other, and chat says so.
- Never sold from the list: items a vendor won't buy (chat says so once), anything a quest still needs, and Scarce items. Holding Shift, or the skip key binding, skips it like the rest. When loot won't fit, always-sell items are offered right after the grays.
- **Several things on a corpse that won't fit:** once you make room, the offer stays on screen while the loot is picked up, then moves straight on to the next item that still won't fit ("After this: 2 more items in the loot window"). When nothing is left, it closes with a line in chat. Before, it closed after the first and often didn't come back.
- **Loot the same corpse again and the offer comes back:** opening a loot window with full bags now offers to make room straight away, without having to try looting first, and a closed offer reappears for whatever is still there. "Not this one" now holds for that loot window only.
- Loot that stacks onto a stack you already carry no longer gets an offer: it fits.

## 0.49.1

- **B closes the loot window while JunkMate's windows are open.** It's borrowed again once looting ends.
- Under the hood: the shared controller cursor (DPad.lua) is now the same in every addon of the suite.
- Under the hood: README refreshed: the ammo warning row says it's for hunters, warriors and rogues; "More from this author" list refreshed.
- Under the hood: when something inside the addon goes wrong, the error log keeps every answer the code was giving back (a function returning a gap, like 1, nil, 3, lost the 3).

## 0.49.0

- **Every option has a tip:** hover a row in the options window, or move the controller's cursor onto it, for one line on what it does.
- **The ammo row shows only for hunters, warriors and rogues,** the classes that shoot bows and guns. Everyone else no longer sees an option they can't use.
- **A shorter `/junkmate help`:** the everyday commands only, then `/junkmate help all` for the full list (it was over 30 lines of chat).

## 0.48.0

- **Skip JunkMate once, on a controller:** holding Shift at a vendor or the bank can't be done with a controller, so there's now a key binding, "Skip JunkMate at the next vendor or bank" (Key Bindings > AddOns > JunkMate), and `/junkmate skip` for a macro. Press it before you open a vendor or the bank: chat says it's set, and then "Skipped this vendor, as you asked" when it's used. Press it again to cancel.
- The options window's hint about Shift now shows only to mouse players; with a controller it points at the new key binding.
- **JunkMate is in the game's Options > AddOns,** with a button that opens its options.
- The options window remembers where you put it.

## 0.47.7

- **Short on gold? The junk now pays for the repairs:** JunkMate sells your junk first, then repairs once the money is in, and says "Sold 3 junk items for 12s, then repaired for 34s." It only says you can't afford it when even the junk money isn't enough.
- **One "skip the banker's chat" setting:** with BagMate installed, BagMate's tick decides. JunkMate's row now says "set in BagMate", so unticking one no longer looks broken because the other one was still on.
- The error-copy window (`/junkmate errors copy`) no longer notes a new error each time it opens.

## 0.47.6

- BagMate 1.3.0 can now ask what each tidy border means, for its color key and item tooltips.

## 0.47.5

- **Quest items stay quest items until you hand the quest in:** a goal that's done (14/14 Golem Isospring) no longer turns its items back into crafting materials.
- **Quest items in the bank say so:** hovering one there tells you a quest still needs it, so you take it out.

## 0.47.4

- **The controller cursor does less in the background:** it only looks the window over while a controller is in use, and once a second (not four times) while it stays on one button.

## 0.47.3

- **Smoother while looting and fighting:** when your bags change (every loot, and every shot for a hunter), JunkMate now counts your junk, works out the Tidy up to-do list and redraws the bag borders once things settle, not once per change. Mid-fight it waits until the fight ends. Making room for loot is as quick as before.
- The vendor arrows on the minimap update five times a second, and only when you move or turn.
- **Smaller saved file:** auction prices nobody has seen for 90 days are let go (anything over 30 days was never acted on), along with an old copy saved under an empty realm name before 0.29.3.
- Errors from other addons cost less: JunkMate only looks closer when an error could be its own, and not again for the same error repeating.

## 0.47.2

- **Quest items the game doesn't mark:** JunkMate now reads what your quests still ask you to collect (for example "Goretusk Snout: 1/3"). When your bags are full, that loot is treated like a quest item, so JunkMate offers to make room for it even though it sells for nothing. It also never offers to sell or destroy something a quest still needs. Once the quest has enough, the item goes back to normal.

## 0.47.1

- **The controller's Y:** a grayed-out button no longer takes the Y (pressing it did nothing, and the game took the press for its own), and the game's yellow pointer is put away if it stays on screen after a window closes (it held the stick and D-pad until the screen was tapped).

## 0.47.0

- **Works with MailMate and BagMate:** with either installed, JunkMate's mail and bank panels leave the screen to their windows, and its lists (what to mail to your other characters, what Tidy up would do at the bank) show there instead.
- **Y presses the main button:** Tidy now in the Tidy window, Sell all on the panel beside a vendor. With a controller, that button shows a Y.
- **The controller's D-pad moves through the Options and Tidy windows (the junk offer keeps its own D-pad buttons):** A presses, B closes, and the cursor goes where you look: Up and Down keep to the same column, Left and Right to the same row, and back the way you came returns you.

## 0.46.3

- **Tidy up:** the list starts under the "Untick what you don't want" hint however many lines it wraps to (on a handheld it ran into the first heading).
- A to-do list with one line isn't numbered: "Nothing to do: everything is where it should be", not "1. Nothing to do".
- The Tidy up to-do panel stays above the game's windows (the auction house's tabs covered its title).

## 0.46.2

- **The Tidy up to-do button no longer says 1 when there's nothing to do.** Its "Nothing to do: everything is where it should be" line was counted as a to-do.

## 0.46.1

- **No more "JunkMate has been blocked" at the auction house:** the Sell button on the "to sell here" panel put the item into the auction window's sell slot itself, which the game counts against an addon, and closing the windows afterwards was blocked. Sell now picks the item up: click the sell slot to drop it in, then post it as usual.
- **The "to sell here" panel stays on top of your bags.** On a handheld the bags open right where the panel sits, and it went underneath them, so after the first Sell the rest of the list seemed to be gone.

## 0.46.0

- **Upgrades marked in your bags and bank:** gear that would be an upgrade for the character you're playing gets a green **+** on its slot, the same mark as on quest rewards, so it's easy to spot. SwiftQuest does the judging (your spec, talents and the gear you have on; gear you can't wear is never marked), and hovering the item says why: "+ Upgrade? over your Flimsy Chain Bracers: +14 armor". Turn it off in the options or with `/junkmate tidy upgrades`. Without SwiftQuest, nothing is marked.
- **One answer to "is it an upgrade?":** with SwiftQuest installed, JunkMate's own checks (gear it would offer when your bags fill, gear it keeps) use SwiftQuest's verdict too, so an item with a green + is never offered up as "no upgrade". Without SwiftQuest it compares item levels, as before.

## 0.45.2

- **The vendor map pin works on Forever:** Forever gives a map pin's position as plain numbers rather than the object other clients use, so reading it failed every time the pin was updated (the new error log caught it: 145 times in a quarter of an hour). Positions are now read either way.

## 0.45.1

- **Learning how Forever marks special materials:** for uncommon or better crafting materials that don't say "Scarce" on a line of their own, JunkMate keeps a copy of their tooltip text in your saved data (up to 60 kinds), so the way Forever marks them can be found and handled.

## 0.45.0

- **Scarce items are always kept:** Forever marks some items Scarce (Pyrite is one). JunkMate spots them from their tooltip and never sells them, marks them to sell, offers to destroy them or suggests the auction house; a Scarce crafting material can still go into your bank or to the alt who uses it. The item's tooltip says "JunkMate won't sell this: Scarce...".
- **`/junkmate scarce`** lists every kind of Scarce item JunkMate has met so far, on any of your characters.

## 0.44.3

- **The to-do panel fits its last line:** "Bank as of ... Updates as your bags change." can wrap onto two lines on a handheld; the panel now grows to fit it instead of the end spilling out below.

## 0.44.2

- **Pyrite and other scarce materials really are kept now:** a profession window opened before 0.43 (when JunkMate started noting recipes not learned yet) now counts every recipe of it that uses a material, so that material is kept for that character ("Selma's Tailoring has recipes that use it") instead of offered for sale. There's no need to open the window again.
- **Old "sell it" marks on uncommon or better materials are dropped:** a mark made by an earlier version no longer sells a green-or-better material at a vendor.

## 0.44.1

- **Every failure goes in the error log:** when a part of JunkMate runs into trouble and carries on (the ones it used to catch quietly), that's now noted in the error log too, with which part it was, as well as Lua errors. `/junkmate errors` shows them; with your saved data shared, they can be read from either device.

## 0.44.0

- **AltGlance keeps what you craft with:** AltGlance's Send materials panel asks JunkMate which materials this character's own professions use (now, to level, or for recipes still to learn) and keeps those in your bags instead of mailing them to your bank alt. The two addons no longer give opposite advice at the mailbox.
- **The to-do list opens clear of the quest tracker:** the Tidy up to-do panel now opens left of the middle of the screen. Drag it anywhere; it stays where you put it.

## 0.43.0

Scarce materials stay with you.

- **Kept for recipes you'll learn later:** when a character opens a profession window, JunkMate now also notes the recipes they haven't learned yet. Their materials are kept for that character ("Selma's Tailoring has recipes still to learn that use it"), not sold. Before, only recipes already learned counted, so a material for later recipes looked unused.
- **Never sold on a guess:** a crafting material no recipe JunkMate has read uses (like Forever's own Pyrite) is kept, quietly, in case a profession you take up later uses it. It isn't sold, marked or put on the to-do list. Sell it yourself whenever you like.
- **Uncommon or better materials never go to a vendor:** when nobody uses a green-or-better material, Tidy up suggests the auction house if it fetches more there, and otherwise leaves it alone.

## 0.42.0

- **Found a bug? Copy it:** when JunkMate hits a Lua error it now notes it (the last 25, repeats counted rather than repeated) and says so in chat once. `/junkmate errors` lists them, `/junkmate errors copy` opens them ready to copy into a comment on CurseForge or an issue on GitHub, and `/junkmate errors clear` empties the log. The game's own error handling is unchanged.

## 0.41.0

- **Tidy up's to-do list, anywhere:** a new note icon on the minimap shows how many things Tidy up has for you to do. Hover it for the list; click it to keep the list on screen (drag it where you like). JunkMate remembers your bank each time it's open, so the list is right away from the bank too, and it **updates itself as you go**: mail an alt, sell at the auction house, log in on another character or open a profession window, and the step drops off. Switch the icon off in the options or with `/junkmate tidy icon`.
- **At the bank, the Tidy up window follows your bags** as they change, without reopening it.
- **The mailbox panel no longer gets stuck on screen:** it goes when the mailbox does, even when Forever doesn't say the mailbox closed (walking away, or opening the bank). The auction house and vendor panels do the same.
- **Drag the side panels:** the mailbox, auction house and vendor panels can be dragged and stay where you put them; `/junkmate panels reset` puts them back beside their windows.
- **Characters you no longer have:** `/junkmate forget <name>` removes one. Characters removed in AltGlance before 0.18.0 (which now tells JunkMate) are dropped by themselves, and a "Log in once on X" step says how to forget X if you deleted them.

## 0.40.1

- **One realm name in all three addons:** when Forever gives an empty realm name and nothing else remembers it, the name is taken from AltGlance the way AltGlance itself does: the one most of that server's characters have, so a stray name saved by an old AltGlance can't split your prices into a second list. JunkMate also checks the name AuctionMate remembers.

## 0.40.0

A check-up of how the newer features fit together.

- **"Sell it" is checked again every time:** an item Tidy up once marked to sell is sold (or offered to destroy) only while it still holds. Once an alt with that profession logs in, or JunkMate isn't sure any more, the mark goes by itself. The auction house and vendor "to sell here" panels list only what Tidy up says now, so an item you've since kept, or an alt now needs, is no longer offered.
- **The bank no longer undoes the tidy:** opening the bank used to top bank stacks up with materials Tidy up had just taken out to sell at the auction house. They now stay in your bags.
- **Guesses stay guesses:** a material matched to a profession only by what kind of material it is (not by a recipe JunkMate has read) is kept, and its tooltip says it's a guess. It is no longer mailed or banked on a guess. Only profession windows JunkMate has read itself count as known: AltGlance remembers only a character's learned recipes, so it can't show that nothing else uses a material.
- **Colored borders in the bank:** the bank window's own slots and a tabbed bank's slots are found however the window is built. `/junkmate tidy borders check` says how many slots it sees and colors, for a bug report if the bank still shows none.
- **One count on the Tidy up window:** "Press Tidy now: 3 moves and 2 to mark for selling", the same at the bottom, and the button is lit whenever pressing it does something.
- **Fits a handheld:** the Tidy up window shows as many plan rows as the screen has room for (scroll for the rest), and a long to-do list ends with "+2 more once these are done" instead of dropping lines.
- **Mail only to your own side:** a character whose faction isn't known isn't offered mail (the same rule as AltGlance). Two alts with the same first name get separate mail.
- **Works with AltGlance and AuctionMate:** a character removed with `/alts forget` is forgotten by JunkMate too; AltGlance's newer profession levels are used when it saw a character more recently; switching AuctionMate off hands pricing back to JunkMate; the "to sell here" panel moves when AuctionMate's window opens, closes or is dragged.
- **Settings for everything:** colored borders, bankers opening the bank straight away, the click-to-open line and auction pricing have rows in the options window (in a new "Auction house" heading) and commands (`/junkmate autoprice` is new).
- **Plain words:** "bank tidy" is now **Tidy up** everywhere, so it isn't confused with restacking the bank (`/junkmate bank`); "AH" is spelled out; the vendor panel says Sell sells every stack of that item; a mistyped command gets a one-line hint instead of the whole list.
- **Lighter:** the borders redraw only when something changed, and JunkMate works out what it doesn't know once per plan, not once per item. A profession window that opens empty is no longer saved as "read".

## 0.39.0

- **Learns leveling from your own game:** when a character opens a profession window, JunkMate notes which of their known recipes aren't gray yet; the materials of those count as "still levels with it" for that character, ahead of JunkMate's built-in leveling guide. The tooltip says "Sylvie still levels Alchemy with it".
- **Never sells what it isn't sure about:** a material JunkMate knows nothing about (no recipe seen, not in its guide, like some Forever-only items) is kept while a crafter's profession window hasn't been read, and the to-do list names it: "Kept for now: Pyrite, Shiny Seashell...".
- **The to-do list says who to fix it on:** "Open the Alchemy window once on Sylvie", and "Log in once on Betty and Tank, so JunkMate sees their professions (it now counts Mining)". Ore is kept until it knows who mines.
- Characters recorded before Mining counted take it from AltGlance when it has seen them, so there's nothing to do for those.

## 0.38.0

- **Your alts' leveling comes before the auction house:** the tidy now knows which materials each profession needs while leveling (cloth for tailoring and first aid, leather and hides, ore for mining's smelting, bars, stone and gems for blacksmithing and engineering, herbs for alchemy, enchanting dusts, essences and shards), and up to what skill. If one of your characters on this realm and side is still below that skill, the material is kept for them (to mail, or to bank for yourself) instead of being suggested for the auction house or a vendor, even before they know a recipe that uses it. The tooltip says so: "Sylvie needs it to level Mining (skill 80, useful until 115)". Once their skill is past it, it's free to sell.
- Mining now counts as a profession that uses ore (smelting), so miners get their ore.

## 0.37.0

- **The bank tidy's to-do list says exactly what:** each item names the items ("Sell 4 at the auction house (about 22s 90c): Silk Cloth x8, Iron Ore x5 and 2 more"), says if any are still in the bank, and where to do it.
- **Colored borders on those items**, in your bags anywhere and in the bank: **blue** to mail to an alt, **gold** for the auction house, **red** for a vendor, **purple** to disenchant, **green** into the bank. Each to-do has a square of its color, so they match at a glance. `/junkmate tidy borders` switches them off or on.

## 0.36.0

- **The tidy works on your bags too, anywhere:** at the auction house and at vendors, JunkMate's "to sell here" panels now list what's in your bags that the tidy says to sell there (what fetches clearly more at the auction house; junk and unused materials a vendor should have), not only what the bank tidy took out of the bank. Hover a vendor row for why. **Keep** on the vendor panel puts the item on your keep list, so it's never suggested again.
- **Opening clams fixed:** the game here only opens things on a click, so JunkMate's opening by itself did nothing. Now a line on screen says "Click to open Big-mouth Clam and 3 more" whenever there's something to open; a click opens it (and the rest by themselves where the game allows, else one per click), taking what's inside. Drag the line to move it; right-click hides it until there's something new; `/junkmate open banner` switches it off. `/junkmate open` opens one at once too.
- **Chat names what was sold, and why:** "Sold as the tidy suggested: Silk Cloth x8, Copper Ore x3 (1s 20c). Sold outgrown or unusable: Tough Jerky x4 (40c)." instead of just a count.

## 0.35.0

- **Straight to your bank:** talking to a banker opens the bank at once, without the "I would like to check my deposit box" step. A banker with anything else to offer (a quest, another choice) shows the chat as usual, and holding Shift always does. `/junkmate banker` switches it off or on.

## 0.34.0

- **"To sell here" at vendors:** whatever the bank tidy said to sell at a vendor, and JunkMate's own selling didn't (Shift held, selling junk or extras switched off, or past the 12 a visit the Buyback tab can hold), is listed beside the vendor window with what it's worth. **Sell** sells one item, **Sell all** sells the lot (up to 12 stacks, so it can all be bought back), and **Keep** takes an item off the list for good. If some of it is still in your bank, the panel says so. Hover a row for the item and why it's there.

## 0.33.2

- **The mailbox and auction house panels always fit on screen:** they sit under AltGlance's "Send materials" panel or AuctionMate's window when there's room, and beside it on smaller screens and handhelds (and never past the screen's edge), so the Send and Sell buttons can always be reached.
- **No more overlapping text in the "for your alts" panel:** each alt is one line ("Bertil  Alchemy, 3"; hover for the full name and what it's for), and the rows start under the hint however many lines it takes.

## 0.33.1

- With Auctionator installed (and not AuctionMate), JunkMate prices what you sell too, falling back to Auctionator's price when the game's look-up gives none.

## 0.33.0

- **JunkMate prices what you sell when AuctionMate isn't installed:** after Sell on the "to sell here" panel puts an item in the auction house's sell slot, JunkMate sets the buyout 1 copper under the lowest listing (the same as the lowest when that one is yours), from the game's live look-up, or else from the lowest at JunkMate's last read. Chat always says the price and why ("Priced Copper Modulator at 19s 94c each (1c under the lowest listing, 19s 95c)"), and warns when a vendor would pay more; if the window won't take the price, chat gives it to type in. With AuctionMate installed, AuctionMate does the pricing instead. With Auctionator (and no AuctionMate), JunkMate still prices it, falling back to Auctionator's price when the game's look-up gives none. It never posts anything.

## 0.32.1

- **Safer mail panel:** its Send buttons are grayed out until you're on the Send Mail tab (and during combat), with a line saying what to do, so a press can never land where the game would block it. JunkMate never types into the game's mail window.
- The panel's title and hint no longer overlap, and it's as wide as AltGlance's "Send materials" panel when it sits under it.

## 0.32.0

- **Mailing your alts works the way AltGlance does on Forever:** the "for your alts" panel at the mailbox now has a **Send** button that attaches up to 12 stacks and sends the mail itself, to the alt's full name (Forever characters have last names, and first names aren't unique). Before, "Fill mail" typed into the game's mail window, which in Forever marks it as touched by an addon so the game's own Send was blocked. Open the Send Mail tab, then press Send; press again for the next mail.

## 0.31.1

- The auction house "to sell here" panel says what its price is: "lowest seen 19s 95c each" (the cheapest listing at JunkMate's last read), not a suggested price. The price you post at is set when the item is in the sell slot.

## 0.31.0

- **The bank tidy remembers what you took out to sell at the auction house.** At the auction house, a "JunkMate: to sell here" panel lists those items (with their usual price), each with a **Sell** button that puts it into the auction house's sell slot, ready for you to post (if the game won't take it straight in, it's put on your cursor to drop in). It sits under AuctionMate's window when that's open. Once an item is posted or sold, it drops off the list.
- At a mailbox, the "for your alts" panel already lists what each alt needs, with Fill mail.

## 0.30.4

- **Easier to read bank tidy:** a dark, neutral card with thin lines between rows; larger, brighter text with calm gold labels; money as plain text ("76s 59c") so lines don't break up; and each to-do item on its own line with its number in a column, so wrapped text lines up under its words. The window is a little wider, so less wraps.

## 0.30.3

- **The bank tidy opens with the bank**, not a second later: it appears right away and updates itself in place once JunkMate has finished restacking the bank.

## 0.30.2

- **Crafters is one short line** ("6 characters, 2 crafters"); hover it to see who crafts what (with levels), then everyone on your realm and faction.
- The last line of the plan no longer runs into the "to move" line at the bottom.

## 0.30.1

- **Only your realm and faction:** characters of the other faction are left out everywhere (the bank tidy's crafters and hover list, "for your alts", and who uses a material on tooltips), as nothing crosses factions in Forever either.

## 0.30.0

- **The bank tidy, easier to read:** the top is now a card of labeled rows instead of a paragraph.
  - **Space:** bank and bags at a glance (orange when tight).
  - **Crafters:** one line per crafter on this realm ("Selma (you): Enchanting, Tailoring"), Cooking and First Aid as a count; hover for everyone with their levels.
  - **In your bank:** what's in it, in plain words ("18 Cooking materials, 16 Tailoring materials, 3 recipes, 7 for your alts, 2 to sell, 6 other items"): materials are counted by which of your professions uses them.
  - **To do:** a short numbered list of what to do next ("1. Press Tidy now: 6 moves", "2. Mail Berta 7 materials at a mailbox", "3. Open the auction house once: 12 stacks of unused materials need a price"), warnings in orange.

## 0.29.6

- The bank tidy no longer mentions characters on other realms: nothing crosses realms in Forever, so only this realm's characters are shown.

## 0.29.5

- **Your characters, at a glance:** instead of every character and every profession in one long line, the bank tidy says how many characters you have here and who crafts what ("Crafters: Berta (Blacksmithing), Selma (you: Enchanting, Tailoring)"), with Cooking and First Aid as a count ("Cooking all, First Aid 9 of 10"). Hover it for everyone, with their profession levels.
- Shorter "For your alts" line, and the panel's text is never cut off.

## 0.29.4

- The bank tidy's "What JunkMate sees" part grows to fit what it has to say (it was cut off), and the plan's group headings show in full.

## 0.29.3

- **Auction prices stay together when Forever forgets the realm's name:** JunkMate keeps prices per realm, and on the odd login where the game gives an empty realm name it used to start a second, empty price list. It now uses the name last seen for that server, the same rule as AltGlance (and now AuctionMate and SwiftQuest), so all of them read the same prices.

## 0.29.2

- **Fixed: JunkMate never remembered your characters.** Forever sometimes reports an empty realm name, and JunkMate then didn't record the character at all, and couldn't tell which realm you were on (so every other character counted as "on other realms"). It now knows characters and realms the way AltGlance does, by the server number every character carries, so your characters on the same realm are found whatever the game says the realm is called.
- **Safer:** JunkMate only says "none of your characters uses it" (and suggests selling materials) once it knows this character's own professions. Before, not knowing them, it could suggest selling cooking meat a cook needs.

## 0.29.1

- **The bank tidy explains a full bank:** "In your bank (52 stacks): materials your professions use (Cooking 20, First Aid 8); 2 recipes; 10 other things JunkMate leaves where they are." And when there's nothing to move but space is tight, it says so (in orange) with what would free room, instead of "everything is in order".
- The "JunkMate: tidy" button under the bank is solid and gold-edged, so it's easy to see.

## 0.29.0

- **Knows your characters straight away when AltGlance is installed:** JunkMate now also reads what AltGlance has recorded (every character it has seen, their professions, and the materials in the recipes they've opened), so the bank tidy, the mail panel and the tooltips know who uses what without logging in on each character again.
- The bank tidy says how many characters it knows on other realms too ("Only this character is known on this realm (14 more on other realms)"): banks and mail don't cross realms, so only this realm's count for moving and mailing.

## 0.28.2

- At the mailbox, JunkMate's "for your alts" panel goes under AltGlance's "Send materials" panel when both are installed, instead of on top of it.

## 0.28.1

- Clearer options for the bank: "Restack the bank when it opens" (putting partial stacks together, as before) and, right under it, "Show the bank tidy panel at the bank" (the plan window; turn it off and the "JunkMate: tidy" button under the bank still opens it).

## 0.28.0

- **"What JunkMate sees" at the top of the bank tidy:** how full the bank and bags are; which of your characters (and their professions) JunkMate knows on this realm; what's worth selling and roughly for how much (auction house, vendor, disenchanting); what your alts need; and plain advice where it would help, such as "log in once on each of your others", "open the Tailoring window once" or "open the auction house once and JunkMate can judge 8 stacks". Warnings in orange, good news in green.
- The window now opens beside the bank every time (unless you turn the plan off), even when there's nothing to move: it says so instead of staying silent.

## 0.27.2

- If the bank tidy ever can't make its plan, it says why in chat instead of doing nothing silently.

## 0.27.1

- **A "JunkMate: tidy" button under the bank window**, with how many moves the plan has: the plan any time, and a sign the tidy looked even when there's nothing to move (it then says so, with a tip if JunkMate doesn't know your other characters yet).
- Fixed: with a big bank, the plan could be skipped if JunkMate's own restacking of the bank took more than a moment. It now waits until that's done.

## 0.27.0

- **Bank tidy:** when the bank opens, JunkMate looks through your bags and bank together and shows a plan beside the bank. Nothing moves until you press **Tidy now**; click any line to leave it out, hover it for why.
  - **To the bank:** crafting materials your own professions use, and recipes.
  - **Out to your bags, for your alts:** materials one of your characters on this realm (same faction) needs for their profession. At a mailbox, a small JunkMate panel lists each alt and a **Fill mail** button addresses the mail, adds a subject and attaches their materials; you press Send.
  - **Out to your bags, to sell:** what clearly fetches more at the auction house, what to disenchant (enchanters), gray junk, and materials none of your characters uses when the auction house pays no more than a vendor. JunkMate sells those at the next vendor (even with "also sell" off: you chose it in the plan), up to 12 a visit so the Buyback tab can undo it.
  - Materials with no auction price yet, and anything JunkMate isn't sure about, stay where they are.
- **JunkMate knows your characters' professions:** each character's are remembered when they log in, and the materials each profession uses are learned from its recipes the first time any character opens that profession's window (until then, the kind of material stands in: cloth for tailors, herbs for alchemists...). Tooltips say who uses a material: "a crafting material; Sylvie needs it (Alchemy)".
- `/junkmate tidy` shows the plan (`tidy off`/`tidy on`; `tidy clear` unmarks everything marked to sell). A tick in the options too. Hold Shift while opening the bank to skip it.

## 0.26.0

The tooltip's statements now always make sense together, and each one shows its evidence.

- **Nothing worth clearly more elsewhere is sold or offered.** Gear JunkMate would sell or offer to destroy, and gray items, are kept when the auction house (after its 5% cut) or, for an enchanter, disenchanting clearly pays more than a vendor: "won't sell this: worth more at the auction house (about 4s 75c; a vendor pays 10c)". Before, the tooltip could say "Best: sell at the auction house" while JunkMate vendored the item.
- **One rule for "clearly more"**, used by both the Best line and what JunkMate sells: a quarter as much again, and at least 50 copper more. Small differences on rough prices aren't called.
- **The Best line shows the worth** on the right ("Best: sell at the auction house ... about 17s 90c").
- **Bind-on-equip reasons say what's known:** the auction price and what a vendor pays; or that a vendor pays more right now (JunkMate still never sells these); or only "it may fetch more" when there's no price.
- **"An upgrade for you" says against what:** "(item level 12; you wear 8 there)" or "(nothing worn there)".
- **Old prices aren't acted on:** auction prices over 30 days old still show (with their age) but don't decide anything.
- **Fixed: grays on your keep list were sold anyway.** The game's "sell all junk" sells every gray; when a gray is kept (keep list, or worth more elsewhere), JunkMate now sells the others one by one and leaves it.

## 0.25.3

- **Fixed: plain armor counted as "a special effect".** The game reports armor as resistance 0, which JunkMate took for a real resistance, so almost any armor was kept and labeled "it has a special effect". Only gear with a Use:, Equip: or Chance on hit: line, or a real fire, frost, nature, shadow or arcane resistance, is kept for that now (and the tooltip says which).
- The tooltip line for items JunkMate leaves alone now reads "JunkMate won't sell this: ..." instead of "JunkMate keeps this: ...", which was unclear.

## 0.25.2

- The ammo lines say "vendor" rather than "seller", like the rest of JunkMate ("the nearest ammo vendor").

## 0.25.1

- The ammo lines say "Nearest ammo: ..." and "the nearest ammo seller", whether you shoot arrows or bullets. The pin still goes on a seller of the kind your weapon uses.

## 0.25.0

- **Low-ammo warning:** with a bow, crossbow or gun, once your arrows or bullets drop below 200 (you can change it), an arrow or bullet shows on the minimap button (yellow, then red and pulsing below 50), a line on screen says how many are left (like the worn-gear line; drag it to move it), and chat says so once.
- **A map pin on the nearest seller:** JunkMate remembers every vendor whose shop sells ammo when you open it, and pins the nearest one that sells your kind while you're low. The pin comes off once you've restocked. Right-click the minimap button, or click the line on screen, to pin it again. A pin you placed yourself is never moved.
- **Map pins clear themselves:** every pin JunkMate places now comes off once its reason is gone, including ones you asked for by clicking a line or right-clicking the button: the repairer's once you've repaired, the vendor's once your junk is sold, the ammo seller's once you've restocked. (Before, a pin from clicking the worn-gear line stayed after repairing.) Pins you placed yourself are never touched.
- Characters whose ranged weapon needs no ammo, or who never carried any, are never warned. Settings: a tick in the options, and `/junkmate ammo` (`ammo 300` sets the level; `ammo banner` hides the line, `ammo reset` puts it back).

## 0.24.0

- **Tidier price lines on tooltips:** Auction and Disenchant now read like the game's own lines, the label on the left and the worth on the right, so the tooltip stays narrow. Disenchant names just the main material ("mostly Strange Dust"); hold Shift to see every material and how many.
- **One short verdict:** "Worth most: disenchanting it." is now a green "Best: disenchant it", "Best: sell at the auction house" or "Best: sell to a vendor". When disenchanting pays most but your character isn't an enchanter, it says "(needs an enchanter)".
- **No more mixed messages:** a bind-on-equip item JunkMate won't sell now says it's "worth more than a vendor pays", instead of "worth more at the auction house" right under a line saying disenchanting pays more.

## 0.23.5

- **Prices stay fresh while you shop:** with the auction house left open, JunkMate reads it again by itself as soon as the game allows (every 15 minutes), quietly, without lines in chat.

## 0.23.4

- Shares how far its read of the auction house has got, so AuctionMate's window can show it ("Reading prices... 40%", then "Prices read 2 min ago").

## 0.23.3

- **Less lag when the auction house opens:** reading every listing now happens once per read (the game can announce the list more than once, which started extra reads), wastes nothing per listing, and stops each frame after a few milliseconds so the game stays smooth however busy the auction house is.

## 0.23.2

- The make-room window's footer speaks to mouse players in mouse terms ("Click Destroy, Not this one or Keep always") and shows the controller buttons only once you use a controller.

## 0.23.1

- **For new installs:** selling outgrown food and gear you can't use starts off (gray junk only), as it would surprise someone who didn't ask for it; it's one tick in the options. A one-time welcome line says what JunkMate does and where to change it. Nothing changes for anyone who already had JunkMate.

## 0.23.0

- **TomTom:** with TomTom installed, the nearest vendor's and repairer's map pins get TomTom's arrow too, removed with the pin. Untick "TomTom's arrow too" in the options to turn it off.
- **Bag addons:** the tooltip line saying what JunkMate does with an item now shows in Bagnon, AdiBags, Baganator and other bag addons' windows too (it used to need the game's own bag buttons).

## 0.22.1

- **With Auctionator installed, JunkMate stands aside at the auction house:** it reads nothing there (no second full read sharing the game's 15-minute limit, no second copy of the prices), takes its prices from Auctionator, and leaves the auction and disenchant lines on tooltips to Auctionator. Its "Worth most" line stays, using Auctionator's prices. `/junkmate scan` points to Auctionator's Full Scan button.

## 0.22.0

- **New: disenchant values on gear tooltips.** Green, blue and purple weapons and armor show what they disenchant into and roughly what that's worth at the auction house ("Disenchant: about 6s 80c (Strange Dust 4-6, sometimes Lesser Astral Essence or Small Glimmering Shard)"). The materials follow the classic disenchanting table by quality and item level; the worth averages over the chances, using JunkMate's auction prices for the materials. Until the materials have auction prices, the line names them without a worth.
- **New: "Worth most" on tooltips:** when a vendor, the auction house (after its 5% cut) or disenchanting clearly pays the most for an item, a line says which. Soulbound items aren't offered the auction house. It replaces 0.21.0's "a vendor pays more" line.
- New setting under Tooltips, and `/junkmate disenchant` to turn the line off or on.

## 0.21.0

- **New: auction prices on item tooltips,** under the vendor price: the lowest buyout each, what your stack would fetch, and how old the price is ("Auction: 80c each, 20 for 16s (today)"). When a vendor pays more than an auction would after the auction house's 5% cut, the tooltip says so. Handy for deciding whether to vendor, auction, craft with or disenchant something.
- **Where the prices come from:** when you open the auction house, JunkMate reads every listing at once (the game allows this once every 15 minutes) and keeps the lowest price per item for your realm and faction. Every search you make there updates prices too. `/junkmate scan` reads again on demand.
- **With Auctionator installed,** its prices fill in items JunkMate hasn't seen, and JunkMate leaves the full read to Auctionator so the two don't fight over the game's 15-minute limit.
- Two new settings under Tooltips: auction prices on tooltips, and reading the auction house when it opens (`/junkmate auction` toggles the line).

## 0.20.1

- **Fixed: the vendor map pin wasn't cleared after selling your junk.** The game stores a pin's position slightly rounded, so JunkMate didn't recognize the pin as its own any more and left it alone (as it does with pins you place yourself). It now remembers where the game actually put it. A pin left over from before can be removed with `/junkmate unpin`.

## 0.20.0

- **Destroy all grays in one press:** when you have two or more gray items, the make-room window adds a button for all of them at once (*"Destroy all 4 gray items (worth 23c)"*; D-pad up on a controller), so one press frees several slots instead of one window per item.
- **Help before the bags are full:** the "Only 2 bag slots left" line now says what would go next (*"Next to go: Broken Fang (5c)"*) and offers to destroy every gray item now.
- **Make room anyway:** when the loot is worth less than anything JunkMate would destroy, the chat line now offers to make room anyway. `/junkmate room` always does, and `/junkmate grays` offers every gray item.
- Those offers are clickable links where the game allows addon links; otherwise the line names the command to type.

## 0.19.0

The make-room window, from the user-experience review:

- **Controller buttons no longer clash with the loot window.** The loot window uses A (loot), X (loot all) and B (close), so pressing A to loot used to destroy an item instead. Now **Y destroys**, the **right shoulder** skips to the next item and the **left shoulder** keeps it always; A and X are the loot window's again. B still closes the make-room window first.
- **The buttons are dimmed while presses don't count yet** (the short pause after the window appears), and light up when they do, so a press is never silently ignored.
- **It opens beside the loot window** while that's open (or beside the quest window, for a quest reward), so it's where you're already looking. If you've dragged it somewhere yourself, it opens there instead.

## 0.18.1

- **Removing the map pin:** with a controller the world map offers no way to remove a pin, so JunkMate adds one: type `/junkmate unpin`, or set the key binding *Key Bindings > AddOns > JunkMate > Remove the map pin* (a controller button works). It removes any map pin, and JunkMate's vendor pin then stays off until the next time you have junk.

## 0.18.0

- **A map pin on the nearest vendor, all by itself:** while you carry junk, the map pin and its arrow sit on the nearest vendor JunkMate knows. It moves when a closer one is nearer, and it's cleared once there's nothing left to sell.
- A map pin you placed yourself is never moved or removed. If you remove JunkMate's pin, it isn't put back on that vendor until the next time you have junk.
- The junk line on screen now just says what your junk is worth, without the vendor's name. The option is now called "Pin the nearest vendor when you have junk".

## 0.17.2

- **Says when it learns a vendor:** the first time any of your characters learns one, by opening their shop or by hovering or targeting them, chat says *"Learned a vendor: Christopher Hewen. All your characters will know them now."* Vendors it already knows stay quiet. (Opening a shop has always taught JunkMate, silently, since 0.14.0.)

## 0.17.1

- **Learning vendors on clients that won't say how far away an NPC is:** targeting a vendor now teaches JunkMate even then (hovering still needs the distance). New: `/junkmate learn` tries to learn your target and says why if it can't.
- The minimap coins no longer depend on one map function some clients may not have.

## 0.17.0

- **Learns vendors without a visit:** hover over or target an NPC close by (within about 10 yards) whose title says they sell things (*General Trade Goods Vendor*, *Bowyer*, *Trade Supplies*, *Innkeeper* and so on), and JunkMate remembers them as a vendor: a gold coin on the minimap while you have junk, and a candidate for "Nearest vendor". Walking through a town fills them in. Trainers, guards, bankers and flight and stable masters are left out.
- The game doesn't tell addons where an NPC stands, so a vendor is learned at your own position, which is why only close ones count. A vendor whose shop you've opened keeps its exact spot.
- The title words are English, so on other languages' clients only opening a shop teaches JunkMate.

## 0.16.0

- **Vendors on the minimap, only while you have junk to sell:**
  - JunkMate switches on the minimap's own vendor tracking (Food & Drink, Reagents and Repair, whichever the game has), so vendors nearby show even if you've never used them, and switches it off again once there's nothing left to sell. Tracking you switched on yourself is left alone.
  - Every vendor you've used gets a gold coin on the minimap while it's in view. Hover a coin for who it is and what they'd pay for your junk.
- Switch it off in the options: "Show vendors on the minimap when you have junk", under *At a vendor*.

## 0.15.1

- **The junk-to-sell line on screen is back, as an option** (off unless you switch it on): "Show the junk-to-sell line on screen" under *At a vendor*, or `/junkmate junkbanner`. It says what your junk is worth and names the nearest vendor; click it for a map pin, drag it to move it, and `/junkmate junkbanner reset` puts it back. The coin on the minimap button shows junk either way.

## 0.15.0

- **The options window is in two columns under headings** (At a vendor, Worn gear, Bags, Tooltips and minimap), about half as tall, so it fits small screens like the Legion Go.
- **The worn-gear line on screen has its own switch** ("Show the worn-gear line on screen", or `/junkmate banner`). With it off, the hammer on the minimap button and the chat line still warn you.
- **Moving it:** hover the line for how; drag it anywhere and it stays there. `/junkmate banner reset` puts it back at the top of the screen.

## 0.14.2

- **No more "Junk to sell" banner on screen:** the gold coin on the minimap button says it instead. Hover the button for what the junk is worth and the nearest vendor you've used; **right-click** it for a map pin on that vendor. Known vendors still say on their tooltip that they'll buy your junk.

## 0.14.1

- **A gold coin on the minimap button** while you carry junk JunkMate would sell, in the bottom-right corner (the hammer for worn gear stays bottom-left, the bag count top-right). Hover the button to see how many items and what they're worth.

## 0.14.0

Finding a vendor whenever you have junk to sell, the way 0.13.0 finds a repairer:

- **A line on screen** while you carry anything JunkMate would sell (gray items, plus outgrown food and gear you can't use if that's switched on) says what it's worth and names the nearest vendor you've used, with the distance kept up to date: *"Junk to sell: 6 items (1s 20c)  Nearest vendor: Mike Miller, 120 yd"*. Click it for a map pin and the arrow; drag it to move it. It goes away at a vendor, and once there's nothing left to sell.
- **Known vendors say so:** their tooltip says *"JunkMate: buys your junk (6 items, 1s 20c)"*, and targeting one says so in chat (once a minute at most).
- JunkMate now remembers every vendor whose shop you open, not just repairers. `/junkmate vendor` names the nearest one and pins it. Switch it all off in the options ("Point to a vendor when you have junk").

## 0.13.0

Finding a repairer while your gear is worn:

- **Minimap repair tracking:** while your gear is worn, JunkMate switches on the minimap's own "Repair" tracking (where the game has it), so repairers show on the minimap, and switches it off again once you've repaired. If you had it on yourself, it's left on.
- **The nearest repairer you've used:** JunkMate remembers every vendor who repairs when you open their shop. While your gear is worn, the worn-gear line names the nearest one, with the distance kept up to date as you move: *"Gear worn: 20% left  Nearest repair: William MacGregor, 180 yd"*. Click the line for a map pin and the arrow to them (drag it to move it, as before). `/junkmate repairer` does the same.
- **Known repairers say so:** their tooltip says *"JunkMate: repairs here"* (with your gear's condition while it's worn), and targeting one while your gear is worn says so in chat.
- The game doesn't tell addons which NPCs repair, so the last two only know repairers you've opened a shop with. Both can be switched off in the options.

## 0.12.0

- **The make-room window says why it picked that item,** and what would go next. JunkMate offers gray items first, then food and drink you have outgrown, then gear that is no upgrade, cheapest first; now it says so for the item on offer:
  - *"Why this one: it's gray junk; the cheapest of 4 gray items."*
  - *"Why this one: with no gray items to offer, it's food you've outgrown (level 5; you also carry level 15)."*
  - *"...it's no upgrade (item level 5; what you wear there is 12)"* or *"...your class can't use mail."*
  - *"Next in line: Torn Pelt (worth 50c)."*

## 0.11.0

- **Opens clams and other "Right Click to Open" items** when your bags get down to the warning level, before warning you. Nine clams become one stack of clam meat and the odd pearl, which frees several slots. One at a time, taking what's inside each (even with auto loot off), and chat says how many slots it freed. Type `/junkmate open` to do it now.
- Never in a fight, never while you're looting something else, and never with a vendor, bank, mailbox, trade or auction window open, where "opening" an item would sell, bank, mail or trade it instead. It stops if one of those opens part way.
- Locked boxes are left alone, and it waits for one free bag slot so what's inside has somewhere to go.
- The tooltip line on things that open says JunkMate will open them when your bags get full. Switch it off in the options.

## 0.10.2

- **Quest rewards when your bags hold nothing junk:** handing in a quest with bags full of things JunkMate normally keeps used to stop at *"nothing in them is something JunkMate would throw away"*. Now, for a quest reward or a quest item only, it offers the cheapest everyday thing it normally keeps (potions, food and drink, or crafting materials), clearly marked *"Normally kept: a crafting material."* Quest items, profession tools, the hearthstone, your keep list, equipment sets and epics are still never offered.
- If there really is nothing it could offer, chat now says to clear your bags at a vendor or the bank first and come back.
- Ordinary loot never reaches into the things JunkMate normally keeps.

## 0.10.1

- The make-room window for a quest reward now also says: *"Or clear your bags at a vendor first and come back."* Closing it is always fine; nothing is destroyed until you press Destroy.

## 0.10.0

- **Quest rewards that won't fit:** when you hand in a quest and your bags are too full for the reward, JunkMate makes room the same way it does for loot: it restacks first, then offers to destroy the cheapest thing you don't need, one press at a time, until there's enough room.
  - If the quest window is still open, the quest is then handed in for you.
  - If the game has closed the quest window (it does when the hand-in fails), chat says to talk to the quest giver again.
  - If there's a reward to choose, JunkMate never chooses: it tells you there's room and you pick.
  - A reward that stacks onto one you already carry needs no room, so nothing is offered for it.

## 0.9.2

- The make-room window now shows what the loot is worth too, so you can compare at a glance: *"Destroy Patchwork Bracers (worth 14c)? To make room for Chunk of Boar Meat x2 (worth 8c)."* Quest items and other loot vendors won't buy show no price.

## 0.9.1

- **Several items that won't fit:** after JunkMate makes room for one item and loots it, it now looks at what's still on the corpse and offers again for the next item, instead of stopping after the first. If what's left isn't worth destroying anything for (a gray worth less than the cheapest thing JunkMate would throw away), chat says so once.

## 0.9.0

- **Sells more than junk:** at a vendor, after the gray items, JunkMate also sells food and drink you've outgrown and gear your class can't use, so you need to make room far less often. At most 12 a visit, so everything sold can still be bought back from the vendor's Buyback tab. Gear you can wear but isn't an upgrade is never sold, only offered when your bags are full. Switch it off in the options.
- **Keeps more of your gear safe:** never offered or sold now:
  - gear in an equipment set;
  - gear with a special effect ("Use:", "Equip:" or "Chance on hit:", such as Riding Gloves or a Carrot on a Stick);
  - gear with resistances;
  - bind-on-equip greens and better, which are worth more at the auction house.
- **Tooltips say what JunkMate does with an item.** Hover anything in your bags: *"JunkMate keeps this: a quest item"*, or *"JunkMate: sold at vendors; 1st to go if your bags fill (outgrown food or drink)"*. Switch it off in the options.

## 0.8.3

Fixes from a code review:

- **Never destroys more than it showed:** if a stack grows after it's offered (restacking topped it up, say), pressing Destroy now offers it again at its new size instead of destroying the bigger stack.
- **After a fight, the window waits a little longer before a press counts** (1.5 seconds), so pressing A to jump while it reappears can't destroy anything.
- Loot that won't go into bags that have room is tried once, not over and over.
- Selling junk one item at a time (only on clients without the game's own Sell All Junk) now checks each slot again before selling, so an item moved into that slot meanwhile is never sold.
- Bank tidying finds the bank's bags on clients that name them differently, and never mistakes your own reagent bag for a bank bag.
- The options window no longer redraws itself on every bag change while it's closed.
- `/junkmate room` no longer says your bags are full when they aren't.

## 0.8.2

- **Quest items in a fight:** if a quest item won't fit while you're fighting, the make-room window shows at once (titled "Make room for the quest item?") instead of waiting for the fight to end, and it skips restacking so it's quick. Click **Destroy** and the quest item is looted straight away, so you can grab it and run. Other loot still waits until the fight is over.
- **New key binding:** Key Bindings > AddOns > JunkMate > "Make room: destroy the offered item". It works mid-fight, when the controller's A button can't be borrowed, so bind it to a key or a controller button combination.
- Fixed: loot that didn't fit while JunkMate was busy restacking the bags was ignored. It's now looted as soon as the restack makes room.

## 0.8.1

- **The make-room window is out of your way:** it now opens on the left side of the screen, above the chat, instead of over the middle. Drag it anywhere and it stays there (`/junkmate room reset` puts it back).
- **In a fight it tucks itself away,** and comes back with the same offer once the fight is over. If your bags fill up mid-fight, it says so in chat and waits until the fight ends.

## 0.8.0

- **Tidies the bank.** When you open your bank, JunkMate puts its partial stacks together, then tops up the bank's partial stacks of crafting materials from your bags. For example, with 15 Linen Cloth in the bank and 7 in your bags, 5 go in to make 20 and 2 stay with you.
- Only crafting materials move from your bags to the bank, and only onto stacks already there: food, potions, ammo and reagents you carry are never taken, and nothing is put into an empty bank slot.
- Works with the bank's own slots and its bags (or bank tabs). Hold **Shift** while opening the bank to skip it, type `/junkmate bank` to run it again, or switch it off in the options.

## 0.7.0

- **Make room for loot.** When something won't fit in your bags, JunkMate first restacks them (that loses nothing). If that doesn't free a slot, a small window offers to destroy the cheapest thing you don't need, so the loot fits: gray items first, then food and drink you've outgrown, then gear that isn't an upgrade. **Nothing is destroyed until you press Destroy** (A on a controller). After that, the loot is picked up for you.
- **Never offered:** quest items, crafting materials, recipes, profession tools (skinning knife, mining pick, fishing poles, enchanting rods...), the hearthstone, soul shards and class reagents, keys, bags, ammo, potions and other consumables, gear that would be an upgrade for your class, anything epic, buff food, and the best food and drink you carry for your level.
- It only offers to make room for loot that's worth it: quest items, crafting materials, green or better, upgrades, or anything worth more than what would go.
- **Not this one** (X) offers the next item; **Keep always** (Y) means JunkMate never offers that item again (`/junkmate keep` lists them, `/junkmate keep clear` empties the list).
- **Restacks on its own** when your bags get down to the warning level, before warning you.
- New commands: `/junkmate room`, `/junkmate restack`, `/junkmate destroyed`. Both new features can be switched off in the options.

## 0.6.4

- **Controller:** when a fight starts, B goes straight back to its usual job, even with a JunkMate window open (it used to stay on closing the window until the fight ended). It closes the window again once the fight is over.

## 0.6.3

- **Worn gear has its own sign:** a pulsing blacksmith's hammer in the bottom-left corner of the minimap button, so it never looks like the bag warning (the yellow number, or the flashing red ! when full, top right). Both can show at once.

## 0.6.2

- The minimap button now shows **how many bag slots are left** (a yellow 3, 2, 1) while your bags are getting full, and a **flashing red !** once they are full. Worn gear still shows the flashing red ! too.

## 0.6.1

- **Controller:** the B button now closes the JunkMate window, like the X and Escape. While it is open, B closes it; once it is closed, B does whatever you have it set to again.

## 0.6.0

- **Bags nearly full warning:** when you are down to your last 4 bag slots, the ! on JunkMate's minimap button lights up yellow, and one line in chat says how many are left. Once the bags are completely full the ! turns red and chat says so once more. Both clear as soon as there is room again.
- The top of the options window now shows your bags' free slots under the gear's condition. Set the warning to 2, 4 or 8 free slots, or turn it off there or with `/junkmate bags`.
- Only ordinary bags count: a herb bag, mining bag or quiver holds just one kind of thing, so its free slots are left out.

## 0.5.0

- **Minimap button:** JunkMate now has its own button on the minimap rim. Click it to open the options; drag it to move it. Hide it with `/junkmate button` or in the options.
- **A red ! for worn gear:** while your gear is below the warning level, a red ! pulses on the minimap button. Click it and the top of the window says how worn your gear is and which piece ("Gear worn: 18% left on [Chestguard]. Time to repair."). With nothing worn it says your gear is fine.

## 0.4.1

- Forever's own tooltip already shows the sell price of the whole stack. For a stack, JunkMate now adds what one is worth ("Sell price each: 3c"), to compare items in stacks of different sizes.

## 0.4.0

- **Vendor price on item tooltips:** hover over an item to see what it sells for at a vendor, and for a stack what the whole stack is worth ("Vendor: 13c each, 20 for 2s 60c"). Items a vendor will not buy say so. If the game already shows its own sell price, JunkMate adds nothing. Turn it off with `/junkmate price` or in the options.

## 0.3.0

- **VendorMate is now JunkMate.** A Retail addon called VendorMate is already on CurseForge, so this one could not be listed there under that name. The slash command is now `/junkmate` (or `/jmate`), the folder is `JunkMate`, and the saved settings are `JunkMateDB`. Nothing else changes. Entries below this one use the old name.

## 0.2.0

- New: a warning when your gear is wearing out. A line appears on screen while your most worn piece is below 25% (or 10% or 50%, your choice), with one line in chat when it first drops below. Drag the on-screen line to move it. Turn it off with `/vendormate worn` or in the options.

## 0.1.0

- First version.
