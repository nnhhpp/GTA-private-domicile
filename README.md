# Private Domicile


![The Moocher, parked by the road](docs/rv_logo.png)

**Rent an '83 Willard Moocher for $1,400 and live in it.** Sleep, sit down, pour a coffee, wash up, grab an apple. No custom menus: it all runs on the game's own prompts, animations and phone.
*Tested with VISE 0.9.7.*

## Controls

The screenshots show keyboard prompts. On a controller **F** is **Y**, and the prompts switch by themselves.

| Where | Button | What happens |
| --- | --- | --- |
| Side door, outside | tap Y / F | Go inside |
| Side door, inside | tap Y / F | Go outside |
| Bed | tap Y / F | Lie down |
| Table benches | tap Y / F | Sit down |
| Coffee maker, apples, sink | **hold** Y / F | Pour coffee, take an apple, freshen up |
| Front of the RV | tap Y / F | Drive |
| Driver's seat, stopped | **hold** Y / F | Go to the back (a tap gets out as usual) |

## Renting: Paradise RVs

Open **Paradise RVs** app on your phone.

| Rent | On the road | Returned |
| :---: | :---: | :---: |
| ![Rental screen](docs/app_rent.jpg) | ![Screen while renting](docs/app_road.jpg) | ![Screen after returning](docs/app_returned.jpg) |
| $1,400 per rent, from BuckMe. RV is dropped off on the nearest road. | Have it brought to you for $60, return it, or pick first or third person for the inside. | It's locked from now on, and any tampering will trigger police attention. |

The rental ends when the RV is wrecked, left alone for 12 game hours, or more than 2 km away. The 12 hours only count while you're away from it, so your time never runs out inside.

**Paradise RV Park** texts you when the RV arrives, before it's picked up, and when the rental is over. Texts wait until you put the phone away.

![Text: your Moocher is parked nearby](docs/text_delivery.jpg)

## Go inside

![The "Go inside" prompt at the side door](docs/go_inside.jpg)

Walk up to the side door. If Jason and Lucia are both close by, they both come in. The RV has to stand about level; on a slope you're asked to find a flatter spot.

You start in first person. Change that in the app or with the game's own view button. Weapons are put away as you go in, and you can take them out again.

## Coffee, apples and the sink

| Coffee | Apples |
| :---: | :---: |
| ![Pour coffee](docs/coffee.jpg) | ![Take an apple](docs/apples.jpg) |

These are the game's own interactions, with its own animations and effects. The icons on the prompt show what each one restores.

## Sit at the table

| Sit down | Use your phone |
| :---: | :---: |
| ![Sitting at the table](docs/table.jpg) | ![Using the phone at the table](docs/table_phone.jpg) |

Take either bench. The other one may join you. The phone works as usual and always opens in first person.

## Sleep

![The "Sleep" prompt at the bed](docs/bed.jpg)

Both undress and lie down. If only one of them is there, only that one sleeps.

| In bed | Pick a time |
| :---: | :---: |
| ![Sleep or get up](docs/in_bed.jpg) | ![Alarm and sleep](docs/wake_menu.jpg) |
| **Sleep** or **Get up** | **Alarm** changes the wake-up time, **Sleep until** starts the night |

You wake up with full stamina and a longer stamina bar, and with the plugin installed you're no longer "Tired".

## Drive off

![The "Drive" prompt at the front](docs/drive.jpg)

Walk to the front to take the wheel. To go to the back again, stop and hold the exit button.

## Don't break in

![Breaking into the returned RV](docs/break_in.jpg)

A returned RV is locked, and it isn't yours anymore. Slim jim the door or smash a window and you get 2 stars at once.

| Notification | Description |
| :---: | :--- |
| ![Text: we've called the police](docs/text_police.jpg) | The rental firm notices. |
| ![Two stars with clothes, face and vehicle icons](docs/wanted.jpg) | Drive off in it and the police are looking for the RV too, not only for your face and clothes. |

## Install

1. Download `Private-Domicile-0.1.zip` from Releases.
2. Close the game.
3. Unzip it into your `vodka-win64` folder, so that `scripts` and `plugins` merge with yours.
4. Start the game, load your save and open Paradise RVs on the phone.

| File | Description |
| --- | --- |
| `scripts\private_domicile.luau` | The mod |
| `scripts\private_domicile\` | Pictures and letters for the phone app |
| `plugins\private_domicile_rest.asi` | Optional: clears "Tired" after a night. Its source is in `src` |

**To remove the mod,** close the game and delete those three.

## Known limits

- The plugin only works on game build 1.0.2.1 and does nothing on any other.
- Texts are pop-ups only. They aren't kept in the Messages app.
- The police always know your face and clothes as well as the RV.

## Credits

How the app gets onto the phone comes from [OberDriver](https://github.com/armaku-mods/OberDriver) by armaku (MIT). The app's letters are [Inter](https://github.com/rsms/inter) (SIL Open Font License). Both licences are in `scripts\private_domicile`.
