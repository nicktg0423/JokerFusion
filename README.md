# JokerFusion

Fuse two Balatro Jokers of the same rarity into one card that does both. The fused card takes one Joker slot, and both Jokers keep working exactly as normal.

## What it does

| | |
|---|---|
| How to fuse | Pull a Joker down off the row, drop it on another Joker, then confirm on the **Fuse?** screen (Fuse or Back). |
| What can fuse | Two Jokers of the **same rarity**: Common with Common, Rare with Rare, Legendary with Legendary. |
| Limits | Two Jokers per card. A fused card can't be fused again. Eternal Jokers can't be fused. |
| When | In the shop, at blind select, between hands, and inside an open pack. Fusing is free. |
| The fused card | Named "Joker + Joker". Its hover shows both effects. The art is the two Jokers split diagonally with a light-blue seam. |

A label above the Joker you're dragging tells you what a drop would do before you let go: Fuse, Different rarity, Already fused, or Eternal. A normal sideways drag still just reorders your Jokers. Buying a Joker never fuses it on its own.

### How a fused card behaves

- **Both Jokers fire at the fused card's slot**, the Joker you dropped onto first, then the other.
- **Every Joker keeps its own values.** Scaling Jokers keep counting, each on its own.
- **Selling** sells both, for both sell values added together. Both "when sold" effects happen.
- **If one half destroys itself** (Gros Michel, Cavendish, Ice Cream, Popcorn, Seltzer, Ramen, Turtle Bean), the other half stays, as a normal Joker in the same slot.
- **Anything that destroys the fused card** (Madness, Ceremonial Dagger, Hex) destroys both.
- **A debuff** on the fused card switches off both halves.
- **Blueprint or Brainstorm copying a fused card** copies both halves. A fused Blueprint copies the Joker to the right of the fused card. A fused Brainstorm in the leftmost slot copies its other half.
- **Ankh or Invisible Joker** copying a fused card makes a fused copy.
- **Editions:** the fused card keeps one. If both Jokers have one, you pick on the Fuse? screen. A Negative keeps its free slot.
- **Stickers:** if either half was Perishable or Rental, the fused card is too.

Buying a Joker still needs a free slot, so five slots can hold up to 9 Jokers (four fused cards and one single). Negatives and extra slots get you further.

## Installation

1. Install [Steamodded](https://github.com/Steamodded/smods) 1.0.0~BETA-1620a or newer, and [Lovely](https://github.com/ethangreen-dev/lovely-injector).
2. Download the latest release, unzip it, and put the folder in your `Mods` folder:

```
Mods/
  JokerFusion/
    JokerFusion.lua
    JokerFusion.json
```

3. Start a run and fuse. The config (Mods, JokerFusion, Config) has one switch to turn fusing on or off.

Fused cards are saved with the run, so Continue keeps them. Don't remove the mod in the middle of a run: the second half of every fused card would be lost.

## Compatibility

- **JokerCrafting:** can't be used at the same time, since both mods use the same drag. If JokerCrafting is on, JokerFusion turns fusing off.
- **ScorePreview:** the score preview counts both halves of a fused card.
- **JokerDisplay:** shows only the first half's numbers on a fused card. The second half still works.
- **Modded Jokers** can be fused. Jokers with an unusual card size (like Half Joker or Photograph) look squashed on a fused card.

This is not the Fusion Jokers mod, which fuses set pairs of Jokers into new hand-drawn Jokers. Here any two Jokers of the same rarity can fuse, both effects stay as they are, and the art is made from the two Jokers.

## License

MIT
