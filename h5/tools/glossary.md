# Live Like This — EN Translation Glossary (jam build)

Scope: `h5/src/locales/en.json` (1100 keys). This file is the single source of
truth for names, terms and tone. If a string disagrees with this glossary,
the glossary wins.

## Tone

- Dry, deadpan, system-narrator voice. Short sentences. The joke is delivered
  flat, never explained. (「健身房的器械没有对此发表意见」→ "The gym
  equipment had no comment on this.")
- Second person for the player ("you"). NPC dialogue stays in straight
  quotes: `Bi Yi: "..."`.
- Event titles keep the book-title brackets: 《不要评价腿》→
  `《No Comments on the Legs》` is wrong; use plain title case without
  brackets is also wrong — keep `《...》` exactly as in zh, translate inside.
  *(Decision: brackets are part of the game's visual identity; they are not
  Chinese punctuation leakage.)*
- No Chinese punctuation in EN text: 。，：；？！、｜～《》→ ASCII equivalents,
  except 《》 in event titles (above) and the ♟ / ◈ badge glyphs, kept as-is.
- Numbers, ¥, placeholders (`{value}`, `{subject}`) copied verbatim.
- Don't soften or moralize. The narrator does not care about you. That's the
  charm.

## Names (pinyin, given-name style as in zh)

| zh | en | notes |
|---|---|---|
| 静太 | Jing Tai | NPC `jing_tai` |
| 林稳 | Lin Wen | NPC `lin_wen` |
| 毕仪 | Bi Yi | NPC `bi_yi` |
| 昆坤 | Kun Kun | NPC `kun_kun` |
| 阿若 | A Ruo | mentioned NPC |
| 浩天天 | Hao Tiantian | mentioned |
| 唐薄 | Tang Bo | mentioned |
| 周开单 | Zhou Kaidan | gym salesperson/coach |
| 莱维 | Levi | mentioned |
| 露斯 | Lu Si | mentioned (npc id `lu_si`) |
| 豆豆人 | Doudou | the body agent's nickname; keep as a name |
| 静态 | Jing Tai | zh text writes 静态 (same pinyin as 静太); the name joke "Jing as in dynamic, Tai as in static" is translated literally |
| 其他人名 | pinyin | transcribe, capitalize each syllable |

Random registration names: replaced with plain English names of similar
flavour (not pinyin), since they are player-name suggestions.

## Currency

- 活钱 → **living money** (the money you live on; keep the slight oddness,
  it is a coined term in zh too). Symbol stays **¥**. Never "yuan/RMB/dollars"
  unless zh says so.

## Body / fitness terms (match domain fields)

| zh | en |
|---|---|
| 健康 | health |
| 精力 | energy |
| 压力 | stress |
| 体脂（率） | body fat |
| 肌肉量 | muscle mass |
| 异常（部位/等级） | anomaly (anomalous part / anomaly level) |
| 疲劳 | fatigue |
| 恢复 | recovery |
| 训练量 | training volume |
| 渐进负荷 | progressive overload |
| 肌酸 | creatine |
| 深蹲 / 硬拉 / 卧推 | squat / deadlift / bench press |
| 腿围 | thigh circumference (context: legs) |
| 显瘦 | slimming / makes you look slimmer |
| 膝部/肩部/腰部/手腕 | knee / shoulder / waist / wrist |
| 不舒服（部位） | discomfort / the uncomfortable spot |
| 受伤 | injury |

## Wishes / commitments / identities

- 愿望 wishes: 想改善身体状态 "I want to feel healthier" · 想变得有劲
  "I want to get stronger" · 想让自己看起来更好 "I want to look better" ·
  想证明自己可以坚持一件事 "I want to prove I can stick with something" ·
  暂时只是想试试看 "Just trying it out for now".
- 年度承诺 annual commitments (escalating): 先让它出现在生活里 "Let it
  show up in your life first" → 尽量保持规律 "Keep it regular, mostly" →
  认真给它留出位置 "Make real room for it" → 把它当成今年的重要事情
  "Treat it as one of this year's main things".
- 身份 identity / 入场理由 entry reason: translated in place; keep the
  bureaucratic flatness (registration is a form, not a pep talk).

## Relationship terms

| zh | en |
|---|---|
| 挚友路线 | close-friend route |
| 恋人路线 | lover route |
| 好感 | affinity |
| 信任 | trust |
| 关系记录 | relationship record |

## Recurring phrasing

- 系统口吻的判定句保持短： "It counts." / "Noted." / "The system has no
  objection."
- 「没有发表意见/没有得到安慰」类： "had no comment" / "Nobody was
  comforted."
- 空气停止流动 → "The air stopped moving." (recurring gag, keep verbatim)
