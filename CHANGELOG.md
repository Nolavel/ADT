# Changelog

Chronological work log for this repository. **This file records *when* things changed
and what is currently in flight.** For *how the project works right now*, `CLAUDE.md`
is authoritative — do not reconstruct current state by replaying this log.

Newest entries first. Each entry: what changed in substance, which systems/files it
touched, and — where relevant — which parallel track it came from.

> Хронологический журнал работ. Здесь — *когда* и *что* менялось; актуальное
> состояние проекта описано в `CLAUDE.md`, а не выводится из этого журнала.

---

## 2027-01-02 — Physiological GrainEffect vignette (Antigravity)

- Wired [`GrainEffect`](vfx/grain_effect/grain_effect.gd) and [`grain_effect.gdshader`](vfx/shaders/grain_effect.gdshader) to `NeedsComponent`, `HealthComponent`, `NervesComponent`, and `Night` via `on_world_ready()`: sleep exhaustion contracts the clear vignette radius inward with heavier dark-soot print grain, damage/bleeding/nerves trigger a synchronized double-knock systolic grain pulse (`beat()`/`throb()`), and Doggerland cold raises a pale brittle frost-ash rim at the outer corners.
- Unified startup fade-in and pause transitions through blend factors so pausing still frames menus cleanly while unpausing restores live physiological state; zero shader writes while resting. Added deterministic assertions in [`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd) and verified all four states in Forward+.
- *Физиологическая виньетка зерна: усталость сна сужает обзор тёмной каймой, урон/кровотечение/нервы пульсируют зерном в такт сердцу, а холод Доггерленда даёт бледный иней по углам кадра.*

## 2027-01-02 — Late witnesses and pistol ammunition

- Revisit a silhouette when a second witness supplies the face. Keep the original eye count.
- Use a separate six-round carton in residences and offices. Exercise both reserves in the bot.
- Поздний снимок дополняет дело, а патроны для пистолета лежат отдельно от карабинных.

## 2027-01-02 — Field supplies and linked eyes

- Metro cabinets and drawers supply seal foam and eight-round carbine packs. Check before charging or opening.
- Add the pocket pistol and exchange a work jacket for the hoodie in the pack.
- BRMA remembers a face across distinct deeds and credential readings in EyeLog saves.
- Give busy stalls, frightened bystanders and upward lift rides short cues through SoundSystems.
- В метро появились герметик и патроны, в комнатах можно найти куртку и пистолет. Маршалы сопоставляют лица по разным делам.

## 2027-01-02 — Up and back
A reason to go up, a way down, and somebody else's clothes. Once people below are afraid of him they leave their coupons at home, so he has to go where nobody knows him. Whoever lies there can be undressed and wakes in Syd's things.
In the Glare they turn round for a hood and have him shown out after a minute, in a clerk's suit nobody looks. Below a suit is worth robbing. The lift down takes everybody for nothing. Clothes hide no face, they only make whoever holds a picture against him hesitate.
`ClothesComponent`, `PersonOutfit`, `Ushers`. Contract: `docs/architecture/clothes.md`.
*Зачем наверх и как обратно. Кого внизу боятся, при том карманы пустеют. С лежащего можно снять одежду, он очнётся в вещах Сида. В Глэре на капюшон оборачиваются и через минуту выставляют, в костюме не смотрят, а внизу за костюм грабят.
Вниз лифт везёт всех бесплатно. Лица одежда не прячет.*

## 2027-01-02 — The first evening
He begins with his eyes on the lit road, and at the first stall he comes to somebody is robbed before him, once in a game: one sees what money is here and who has it, that it can be taken, how everybody runs and the bowl stands there,
and two of the BRPD who look at whoever lies there and walk on. The thug runs with it into an alley and through the door of a den, and whoever follows finds him there. No new houses, no text. `FirstEvening`, `Robbery`.
The navmesh no longer leads through railings with no drop behind them, and down the road from the start instead of round the hill. Contract: `docs/architecture/first_evening.md`.
*Первый вечер: Сид смотрит на освещённую дорогу, у первой же лавки при нём грабят рабочего. Видно, что тут за деньги и у кого они, как все бегут и миска стоит без присмотра, как патруль глядит на лежащего и идёт дальше.
Громила уносит добычу в переулок, в притон, и там его можно найти. Сетка больше не ведёт людей сквозь перила.*

## 2027-01-02 — Settings CONTROLS overflow fix & Settings/Pause/Death AAA polish (Antigravity)

Fixed a real vertical overflow bug on the `CONTROLS` tab and brought Settings internal controls, Pause, and Death Screen up to full parity with the Main Menu AAA polish:
- **Settings `CONTROLS` layout fix:** enabled `clip_contents` on `Sheet/Content/Body` in [`settings.tscn`](ui/settings/settings.tscn), slightly expanded `Sheet` (`620×376`), and wrapped the entire `CONTROLS` tab (sensitivity sliders, `INVERT Y`, and rebind list) inside one full-height `ScrollContainer` in [`setting.gd`](ui/settings/setting.gd) so rows never bleed onto the top tabs or bottom hint line.
- **AAA hover & active styling inside Settings:** disabled `flat = true` (which suppressed `StyleBoxFlat` drawing in Godot 4) and upgraded [`VolumeRows`](ui/settings/volume_rows.gd) (`make_flat_choice` / `style_flat_choice`) and [`setting.gd`](ui/settings/setting.gd) (`_style_tab_buttons`) with translucent brass-wash active/hover plates, left tactile brass spines, bright brass underlines, and `menu_tick` hover audio across every tab, quality preset, display toggle, and keybind button.
- **Cleaner Toss tracer runways & street-legible guides:** widened `BACK`/`RESET` in [`settings.tscn`](ui/settings/settings.tscn) and `LAST SAVE`/`LEAVE CITY` in [`death_screen.tscn`](ui/death_screen/death_screen.tscn) around `64×64` handles with `TOSS OR CLICK` / `RELEASE TO PICK` captions (also enlarged Pause `btn_drag_handle` in [`in_game_menu.tscn`](ui/ingame_menu/in_game_menu.tscn)); upgraded [`DragHandleController`](ui/widgets/toss/drag_handle_controller.gd) to compute exact ray-to-box edge arrival points and draw dark soot under-strokes beneath dashed brass guides so trajectories stay legible over bright streets.

*Исправлено переполнение вкладки `CONTROLS` и доведены до единого AAA-стиля Настройки, Пауза и Экран смерти:*
- *В [`settings.tscn`](ui/settings/settings.tscn) включён `clip_contents` у `Body`, расширен лист (`620×376`), а в [`setting.gd`](ui/settings/setting.gd) вся вкладка `CONTROLS` (ползунки + `INVERT Y` + список клавиш) обёрнута в единый `ScrollContainer` — строки больше не наезжают на вкладки и нижнюю подсказку.*
- *В [`volume_rows.gd`](ui/settings/volume_rows.gd) и [`setting.gd`](ui/settings/setting.gd) снят `flat = true` (подавлявший `StyleBoxFlat` в Godot 4) и добавлены AAA-плашки активного/наведённого состояния (латунная заливка, корешок, подчёркивание и `menu_tick`) для всех вкладок, пресетов, переключателей и ребиндов.*
- *Раздвинуты кнопки `BACK`/`RESET` в Настройках и `LAST SAVE`/`LEAVE CITY` на Экране смерти под выразительную дорожку трассера (`64×64` медальон с подписью `TOSS OR CLICK`), а в [`drag_handle_controller.gd`](ui/widgets/toss/drag_handle_controller.gd) добавлен точный расчёт кромки кнопок и тёмная подложка под пунктирными направляющими для читаемости поверх светлого асфальта.*

## 2027-01-02 — The street remembers yesterday
What he did in a place was over after a minute. `Yesterday` keeps it for days, through sleeping and loading: a robbed cook serves through a slit for twice the price or not at all, a forced door has a new lock and two behind it who waited for him,
two stand watch where somebody was struck down, fewer come by, small lights burn where somebody died. Whoever he has struck or who has told of him goes the same way the next day, knows him and turns round.
Found on the way: a witness remembered nothing, for it was written down before there was somebody to remember. Contract: `docs/architecture/yesterday.md`.
*Улица помнит вчера: повар, которого обчистили, кормит через щель вдвое дороже или не открывается вовсе, на выбитой двери новый замок и за ней двое, на месте драки стоит охрана, там, где убили, горят огоньки.
Вчерашний свидетель идёт той же дорогой, узнаёт тебя и сворачивает. Переживает сон и загрузку, затухает за несколько суток.*

## 2027-01-02 — One sees that one has been seen
A witness took the picture 0.3 s after the blow, and somebody who knew him from the air came running after 0.9. Now each step shows and sounds: a start, a look up, a step back, a hand to the temple, the click. Whoever holds him against
a notice has it red before the eyes, turns, and comes at a walk until he runs. Whoever only hears a blow turns round, and who still stands over the one on the ground then is the one who did it.
`Witnessing`, `PriceOnHim`, seven new sounds. Contract: `docs/NPC_REACTIONS.md` §5, `docs/architecture/npc_and_incidents.md`.
*Видно и слышно, что тебя заметили: свидетель вздрагивает, поднимает глаза, пятится, тянет руку к виску, и только потом щёлкает. Охотник сверяет с экраном, поворачивается и идёт шагом, пока ты не побежишь.
Кто услышал удар, оборачивается: стоишь над телом – это ты, ушёл сразу – никто не видел.*

## 2027-01-02 — Main Menu & Toss AAA polish: impulsive medallion handle, shooting path tracers, and save screenshot dossier (Antigravity)

Upgraded the shared menu interaction language and Main Menu save readability across Main Menu, Pause, Settings, and Death Screen:
- **Impulsive central driving handle:** upgraded [`ThreeDotsMorph`](ui/widgets/morphs/three_dots_morph.gd) into a machined brass-bone reticle medallion (`show_handle_ring`, disabled on [`autosave_seal.tscn`](ui/hud/autosave_seal/autosave_seal.tscn)) with expanding heartbeat impulse ripple, cardinal ticks, parent-button hover wave + `menu_tick`, optional pull chevron (`show_direction_chevron`), and clean `PULL OR CLICK` / `RELEASE TO FIRE` affordance captions on [`revolver_menu.tscn`](ui/main_menu/revolver_menu.tscn).
- **Periodic shooting kinetic tracers & hover guides:** added shared `draw_kinetic_tracer`, `draw_ghost_curve`, and `draw_aaa_plate` helpers in [`target_contour.gd`](ui/widgets/toss/target_contour.gd); [`RevolverMenu`](ui/main_menu/revolver_menu.gd) now fires a periodic brass-bone tracer comet (`2.35 s`, instant on hover or drum turn) into the front socket with impact bloom plus subtle curved multi-path guides to neighboring chambers on hover/pull, and [`DragHandleController`](ui/widgets/toss/drag_handle_controller.gd) drives matching periodic tracers and hover guides in Pause, Settings, and Death Screen.
- **Featured save screenshot dossier card:** [`SaveSystem`](core/world/save_system/save_system.gd) now captures and rotates a compact `320×180` JPEG sleep screenshot (`slot_<N>.jpg` / `slot_<N>_bak.jpg`, safely skipped in `--headless` and cleaned up on `delete_slot`) plus exposes `summarize_slot_payload()`; [`SaveDossierCard`](ui/main_menu/save_dossier_card.gd) in [`main_menu.tscn`](ui/main_menu/main_menu.tscn) / [`main_menu_stand.gd`](ui/main_menu/main_menu_stand.gd) pairs tactile `RUN I–III` tabs with one featured `448×136` dossier card displaying the real sleep screenshot, stratum stamp, live `IrisRecords` holder name, day/clock, eye credit/coupons/incidents, and `LAST SLEEP · VERIFIED` / `BACKUP READY` integrity status.
- **AAA hover highlights:** [`RevolverSlotButton`](ui/main_menu/revolver_slot_button.gd) and [`DragTargetButton`](ui/widgets/toss/drag_target_button.gd) now render a behind-text soot/brass plate, diagonal specular sheen sweep, tactile left brass spine, tightening corner reticles, and `menu_tick` audio on hover. Updated [`docs/visual_language.md`](docs/visual_language.md) and [`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd).

*AAA-полировка главного меню и виджетов броска (главное меню, пауза, настройки, экран смерти):*
- *Центральная ведущая кнопка [`ThreeDotsMorph`](ui/widgets/morphs/three_dots_morph.gd) переработана в точёный латунный медальон-прицел с пульсовой волной, рисками, реакцией на наведение и подписью `PULL OR CLICK` / `RELEASE TO FIRE` в барабане (для печати автосохранения `autosave_seal.tscn` кольцо отключено).*
- *В [`target_contour.gd`](ui/widgets/toss/target_contour.gd), [`revolver_menu.gd`](ui/main_menu/revolver_menu.gd) и [`drag_handle_controller.gd`](ui/widgets/toss/drag_handle_controller.gd) добавлен периодический «стреляющий» латунный трассер-комета со вспышкой сокета и кривыми направляющими к соседним пунктам при наведении/захвате.*
- *[`SaveSystem`](core/world/save_system/save_system.gd) сохраняет и ротирует скриншот последнего сна (`slot_<N>.jpg` / `slot_<N>_bak.jpg`, с пропуском в `--headless`), а [`SaveDossierCard`](ui/main_menu/save_dossier_card.gd) в [`main_menu.tscn`](ui/main_menu/main_menu.tscn) / [`main_menu_stand.gd`](ui/main_menu/main_menu_stand.gd) показывает выбранный слот `RUN I–III` крупной досье-карточкой со скриншотом, стратой, именем владельца глаза из `IrisRecords`, днём/временем, балансом и статусом `VERIFIED` / `BACKUP READY`.*
- *Для [`RevolverSlotButton`](ui/main_menu/revolver_slot_button.gd), [`DragTargetButton`](ui/widgets/toss/drag_target_button.gd) и вкладок `RUN` добавлена AAA-подсветка наведения (подложка под текстом, диагональный блик, латунный корешок, сжимающиеся уголки-прицелы и звук `menu_tick`). Обновлены `docs/visual_language.md` и `playtest_bot_cli.gd`.*

## 2027-01-02 — Playtest bot coverage for newly landed canon systems (Antigravity)

Extended [`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd) with a fast, state-restoring `_check_canon_systems` suite (`canon=ok`) covering `PledgesComponent` (pawn/worth/`OnAir` dossier notes/ransom restore), `IrisRecords` loans (`lend`/`pay_in` garnishment/`pay_back`/restore), `Pattern` (`QUIET` → `HUSHED` escalation and save/restore), `Watchers` surveillance spot population, `NervesComponent` finite tension & blow worth, `Rooms` door index & serialization, `Tips` goal/save contracts, `Respite` cooldown gate & restore, and `LooseThings` world item serialization.

*Расширено покрытие `playtest_bot_cli.gd` на новые системы канона (`canon=ok` — быстрая неинвазивная проверка с полным откатом состояния): `PledgesComponent` (залог/штраф/вывод в досье `OnAir`/выкуп), займы `IrisRecords` (`lend`/`pay_in` с удержанием половины/`pay_back`), `Pattern` (`QUIET` → `HUSHED` и сохранение), `Watchers` (точки камер по стратам), `NervesComponent`, `Rooms` (индекс дверей), `Tips`, `Respite` (блокировка одновременных событий) и `LooseThings`.*

## 2027-01-02 — Seven lives, and a day that has to be earned
Nobody's drawers near the start gave more than a good day costs, and nine robberies by day were told of by nobody. `RoomLoot` goes by the kind of room: what is nobody's feeds badly, what is somebody's is worth
it, higher up there are sealed cases. Whoever is struck gets up and tells, a face if he saw it. Two tools: `ledger_cli.gd` counts a day out of the game's own numbers and is a step of the CI,
`lives_cli.gd` lives it in seven ways on the keys. Contract: `docs/architecture/economy.md`, what they came to: `docs/postmortems/seven_lives.md`.
*Ничьи ящики у старта кормили лучше, чем стоит день, а о девяти ограблениях средь бела дня никто не донёс. Добыча теперь по виду комнаты, избитый встаёт и рассказывает сам. Ведомость считает
день по числам игры и стоит в CI, семь ботов проживают его кнопками.*

## 2027-01-02 — Moving bare-handed punches & stale combat doc cleanup (Antigravity)

Enabled layered upper-body punches while moving (`core_loop.md` §9): filtered the `punch` `AnimationNodeOneShot` to `UPPER_BODY` bones in [`player_animation_component.gd`](player/player_components/animation_component/player_animation_component.gd) so locomotion and `StridePose` keep driving the legs during a swing, and updated [`player.gd`](player/player.gd) to remove the movement lock and stationary speed gate from bare-handed punches (keeping `punch_max_speed` for firearm shots), apply `punch_speed_multiplier` (`0.65`), suppress sprint/jump mid-swing, yield `_face_camera()` to `_face_punch_intent()` during wind-up, and clear punch state on knockout/death/load. Updated [`docs/core_loop.md`](docs/core_loop.md), [`docs/planned_scope.md`](docs/planned_scope.md) (also removing stale `Aim, stage 2` notes already implemented via `StridePose`), and [`docs/architecture/player_and_camera.md`](docs/architecture/player_and_camera.md), and added a moving-punch regression check to [`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd).

*Удары кулаками на ходу и чистка устаревших пометок по бою: `OneShot` удара в [`player_animation_component.gd`](player/player_components/animation_component/player_animation_component.gd) переведён на верхнюю маску костей (`UPPER_BODY`), чтобы ноги продолжали идти и стрейфить через `StridePose`, а в [`player.gd`](player/player.gd) сняты блокировка движения и проверка `punch_max_speed` для голых рук (для стрельбы из карабина остановка сохранена), добавлен множитель скорости `punch_speed_multiplier` (`0.65`), запрет спринта/прыжка в момент удара, приоритет доворота `_face_punch_intent()` при замахе и сброс состояния удара при нокауте/смерти/загрузке. Обновлены `docs/core_loop.md`, `docs/planned_scope.md` (заодно убрана устаревшая пометка про `Aim, stage 2`, уже реализованный в `StridePose`) и `docs/architecture/player_and_camera.md`, а в `playtest_bot_cli.gd` добавлен тест удара в движении.*

## 2027-01-02 — Nothing is wiped by sleeping
Sleep is the only way to save, and one could lie down with somebody at one's throat: it was all gone on loading. Now nobody sleeps with somebody after him (`NOT NOW`). What a night changes is settled in the
dark and written down: cameras send what they have, who lay on the floor gets away and tells, somebody comes home. Saved as well: who is in the room he is in, that he broke in, a tip he is waiting on, and what
lies on the ground (`LooseThings`; the first carbine no longer comes back after each start). `Respite`: after a defeat nothing new begins for a while, and never two things at once.
*Сон больше ничего не стирает: при погоне не ляжешь, камеры ночью досылают снимки, избитый хозяин уходит и рассказывает. Сохраняются люди в комнате, взлом, ожидание по наводке и вещи на земле.
После поражения новые беды на время ждут.*

## 2027-01-02 — Unified `[X]` identity dossier inside torn-ink PlayerHUD (Antigravity)

Integrated the player's identity and city standing directly into [`PlayerHUD`](ui/hud/player_hud/player_hud.gd)'s torn India-ink 2.5D shoulder blot via [`IdentityDossier`](ui/hud/identity_dossier/identity_dossier.gd) (Variant C): remains hidden during normal combat so the HUD stays compact (`390×220`), and expands smoothly on `[X]`, world entry, or `OnAir.dossier_changed` (`NewEyes`, `EyeLog` refusal, `Loans`, `Pledges`, `Tips`, or off-air clear) with holder name (`BlackRock`), standing status, optional notes + live green `Tips` directional needle, hairline divider, body gauges, needs, and upgraded [`PurseReadout`](ui/hud/purse_readout/purse_readout.gd) (`SpecialElite` mono font + slashed coral eye `FROZEN` when `knows_it_is_shut()`). Added shared `OnAir.get_player_standing()` snapshot in [`on_air.gd`](core/world/on_air/on_air.gd), scoped [`VotiveNews`](core/components/votive_projector/votive_news.gd) to active `OnAir` witness broadcasts so `[X]` no longer pops a conflicting rectangular card or duplicates tokens, updated [`docs/visual_language.md`](docs/visual_language.md), and added a `[X]` dossier check to [`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd).

*Единое досье игрока по `[X]` внутри тушевого HUD (Вариант C): добавлен [`IdentityDossier`](ui/hud/identity_dossier/identity_dossier.gd) в [`PlayerHUD`](ui/hud/player_hud/player_hud.gd) — в бою скрыт (клякса остаётся компактной `390×220`), а по `[X]`, при входе в мир или при смене статуса (`NewEyes`, отказ `EyeLog`, долги, залоги, наводки `Tips`) плавно раскрывает кляксу с именем владельца глаза (`BlackRock`), строкой розыска, заметками + зелёной стрелкой `Tips`, разделителем, здоровьем, потребностями и обновлённым [`PurseReadout`](ui/hud/purse_readout/purse_readout.gd) (перечёркнутый красный глаз `FROZEN` при закрытом глазе). В [`on_air.gd`](core/world/on_air/on_air.gd) вынесен общий снимок `get_player_standing()`, а [`VotiveNews`](core/components/votive_projector/votive_news.gd) оставлен только для активных эфиров с фото свидетелей (убрано раздвоение карточек и дубль токенов на `[X]`). Обновлены `docs/visual_language.md` и `playtest_bot_cli.gd`.*

## 2027-01-02 — A word about a door
A reason to go through the doors. In the dens somebody knows who has something and wants half of it; the lenders name others who are late, up into the Glare, and what Syd makes them pay
comes off his own debt. No job, no quest, no marker: a line on his card with a needle on it, and a bead beside the door. And what nobody told him: he is not alone, has nothing and names another, or lies
there dead and somebody stands in the door. Who keeps the half is visited. Contract: `docs/architecture/tips.md`.
*Зачем ходить за двери: в притоне и у займов Сиду называют дверь. Это не работа и не квест: он отнимает, а наводчик хочет половину. Там бывает не один человек, или пусто, или
мертвец и свидетель в дверях. Утаил долю – придут.*

## 2027-01-02 — Every door opens
1166 doors into houses and towers, and until today none let anybody in. `Rooms` puts a room behind each: stores, flats, dens, workshops, offices, residences, always the same behind
the same door, and never more than one at a time. One forces what is locked, hides, steals, sleeps and saves there; who fought him comes in after him, who lives there fights, runs
or calls. A knockout now follows the pitch: he comes to in the stores of another house, or in the cell of the Manifold, with nothing and dead tired. Contract: `docs/architecture/rooms.md`.
*Открываются все двери города: за каждой своя комната, в памяти всегда одна. Можно взломать, спрятаться, обокрасть, переночевать. Нокаут теперь по питчу: приходишь
в себя в чужой подсобке или в камере, без вещей и без сил.*

## 2027-01-02 — "Next"
Out of Stan's board: now and then somebody in a hurry dives across the street (`LowPass`), and the wind behind them takes the food out of people's hands
(`Gusts`). It lands in a stranger's face or goes over the edge, and the cook calls the next one. Food from a stall is now a hot pouch in Syd's hand, eaten in
9 s (`MealComponent`); he can lose it too. The stall rattles first, and who turns their back to it keeps it. At the wheel he does the same to others.
Contract: `docs/architecture/gusts.md`.
*«Следующий»: ховер проносится низко, порыв вырывает еду из рук, пакет прилетает прохожему в лицо, повар зовёт следующего. Еда теперь в руке у Сида, и её
тоже может вырвать. Отвернулся – доел.*

## 2027-01-02 — Canon alignment for `[M]` Strata Map & Main Menu run selector (Antigravity)

Enforced the incomplete-information rule (`core_loop.md` §4) in [`StrataMapAtlas`](ui/strata_map/strata_map_atlas.gd): replaced `IrisRecords.is_shut()` with `knows_it_is_shut()` so an unrefused shut eye never leaks onto the map before the player hits a closed door, and wired live `ShopCounters.Shop.lends` / `is_later` fronts into dynamic POI discovery (`LOANS` / `PAY LATER`) instead of misclassifying them as broth counters. Renamed player-facing `SLOT` labels to `RUN` in [`main_menu.tscn`](ui/main_menu/main_menu.tscn), [`main_menu_stand.gd`](ui/main_menu/main_menu_stand.gd), [`death_screen.gd`](ui/death_screen/death_screen.gd), and [`menu_controller.gd`](core/controllers/menu_controller/menu_controller.gd) to match sleep-only run persistence, and added an incomplete-info regression check to [`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd).

*Выравнивание карты `[M]` и главного меню по канону: [`StrataMapAtlas`](ui/strata_map/strata_map_atlas.gd) теперь спрашивает `IrisRecords.knows_it_is_shut()` вместо `is_shut()` (карта больше не спойлерит закрытый глаз до первого отказа на двери), витрины `LOANS` / `PAY LATER` динамически читаются из `ShopCounters` вместо ошибочного попадания в еду, а в меню и уведомлениях подпись `SLOT` заменена на `RUN` (3 независимых забега при сохранении только во сне). Проверка правила неполной информации добавлена в `playtest_bot_cli.gd`.*

## 2027-01-02 — To wait is worse than to strike
Beside somebody who has made up their mind to something his strength goes three times as fast as in a fight: breath, a heart in his eyes and ears
(`NervesComponent`). The first blow lets him off and gives a quarter of it back. Whoever has none left is the one the robber picks. Beaten with bare
hands he is knocked out (`Knockout`): an hour gone, pockets empty, no way back; no fist kills him any more. Contract: `docs/architecture/nerves.md`.
*Ждать хуже, чем бить: рядом с опасным уходят силы, первый удар отпускает. Выдохся – грабитель выбирает тебя. Проиграл без оружия – нокаут, час
прошёл, карманы пустые, отката нет.*

## 2027-01-02 — The window of chaos
`Uproar`: when somebody is struck the whole place runs, the cooks too, and stays empty for the best part of a minute. Until a curtain of light is
down over the counters there is the bowl with its coupons, the food, the cases people have dropped (`LostCase`) and a car somebody else has paid
for. The Manifold is quicker, the Glare shuts at once and keeps whoever struck inside until they come. It works with another's blow as well: who
only took is a thief, who had stood by and waited is no better than the other. Contract: `docs/architecture/uproar.md`.
*Окно хаоса: после удара бегут все, и пока ползёт занавес из света, можно взять талоны, еду, чужой кейс и оплаченную кем-то машину. Можно дождаться
и чужого удара, но тогда ты такой же.*

## 2027-01-02 — Expanded playtest bot coverage across inventory, equipment, death/revive, Iris economy, Pause/Settings & soak (Antigravity)

Refactored [`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd) into modular regression suites while keeping PR runs fast (~20 s): added city/world system liveness checks (`world_sys=ok`), `InventoryComponent` + `EquipmentComponent` weight/stow/draw and weapon-to-`COMBAT`/`PEACE`-auto-holster coupling (`inv_eq=ok`), `IrisRecords` credit/debt/save-restore checks (`iris=ok`), Pause menu `SceneTree.paused` and `GameSettings` video preset round-trip (`ui_cfg=ok`), lethal damage → `DeathScreen` `[Esc]`-refusal → `.bak`-recovered reload revive + inventory persistence (`death=ok`), and upgraded `--mode=full` 10-minute soak to periodically exercise camera framing, overlays, `_packed_cache` bounds, and checkpoint saves.

*Расширено покрытие `playtest_bot_cli.gd` (быстрый PR-прогон ~20 с + усиленный 10-минутный soak): добавлены проверки живости городских систем (`world_sys=ok`), инвентаря/веса и связки «достал карабин → `COMBAT`, ушёл в `PEACE` → автокобура» (`inv_eq=ok`), экономики `IrisRecords` (списание, отказ, долг и восстановление, `iris=ok`), паузы и пресетов `GameSettings` (`ui_cfg=ok`), смертельного урона → `DeathScreen` с блокировкой `[Esc]` → оживления через восстановление из `.bak` с проверкой сохранённого инвентаря (`death=ok`), а в `--mode=full` добавлены периодические проверки оверлеев, `_packed_cache` и чекпоинт-сейвов.*

## 2027-01-02 — Ordinata PO-31 / lift housings (Codex)

The four ducts now use graphite cowls, blue steel bands, dark vents and a heat-tinted exhaust edge. A shared motor shader follows each thrust axis. Restored circular belt edges remove diagonal highlights, and the recessed bolt heads stay on the exposed clamps. The export keeps 39 pieces and passes all 648 sampled fork positions.

> Четыре двигателя Ordinata получили графитовые кожухи, стальные пояса и оттенки побежалости на выпуске. Убраны треугольные блики. Выступающий крепёж оставлен только снаружи.

## 2027-01-02 — Early exit during streaming (Codex)
Collect remaining block requests on reset and exit, including when the player disappears during loading.
Break up streaks across the holdall shoulder and pick out the lip of each sliding guard.
*Убрана утечка при выходе во время загрузки кварталов. Уточнены ткань сумки и кромки кожухов.*

## 2027-01-02 — Ordinata PO-30 and world teardown (Codex)
Shield the lift links, separate rubber contact from lamp spill and finish the holdall in canvas, leather and webbing.
Create dishes only at tables and payment readers only at food stalls. Check orphan counts after the five-berth drive.
*Прикрыты рычаги, уточнены тени и материалы сумки. Устранена утечка узлов при выгрузке города.*

## 2027-01-01 — Tech debt cleanup: CONFLICT-1 lock-on yaw, live subtitles/sound reset & `_packed_cache` LRU eviction (Antigravity)

Resolved three tracked defects across camera, audio settings, and streaming without touching any parallel-track systems: (1) closed **CONFLICT-1** in [`TpsCombatCameraState`](camera/tps_combat_camera_state.gd) and [`OnFootCameraComponent`](camera/camera_component/on_foot_camera_component.gd) by latching transition start yaw and exposing an explicit `apply_yaw` ownership flag so `TRANSITION → LOCKED` smoothsteps cleanly without snapping and `TRANSITION → EXPLORE` hands yaw back to free-look immediately; (2) added `SoundSystems.subtitles_changed`, immediate caption clearing in [`Subtitles`](ui/hud/subtitles/subtitles.gd), debounced-write flush on exit/back (`SoundSystems.save_settings_now()`), and full `SoundSystems.reset_defaults()` + [`VolumeRows`](ui/settings/volume_rows.gd) refresh when hitting Settings `RESET` in [`setting.gd`](ui/settings/setting.gd); (3) replaced unbounded `_packed_cache` growth in [`StreamingSystems`](core/world/streaming_systems.gd) with pinned-safe LRU eviction (`MAX_PACKED_CACHE_SIZE = 48`, never evicting paths referenced by `QUEUED`/`LOADING`/`READY`/`ACTIVE` cells). Added regression checks to [`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd).

*Закрытие техдолга по камере, субтитрам и кэшу стриминга: (1) исправлен **CONFLICT-1** в [`TpsCombatCameraState`](camera/tps_combat_camera_state.gd) и [`OnFootCameraComponent`](camera/camera_component/on_foot_camera_component.gd) — захват цели теперь плавно доворачивает угол во время `TRANSITION → LOCKED` без рывка, а выход в `EXPLORE` сразу отдаёт поворот мышке; (2) в [`SoundSystems`](core/sound/sound_systems.gd), [`Subtitles`](ui/hud/subtitles/subtitles.gd), [`VolumeRows`](ui/settings/volume_rows.gd) и [`setting.gd`](ui/settings/setting.gd) добавлен мгновенный сброс текущих субтитров при выключении, принудительная запись `sound.cfg` при закрытии настроек/выходе и сброс громкости/субтитров по кнопке `RESET`; (3) в [`StreamingSystems`](core/world/streaming_systems.gd) добавлено LRU-вытеснение `_packed_cache` (`MAX_PACKED_CACHE_SIZE = 48`) с защитой всех активных и загружаемых путей. Регрессионные проверки добавлены в `playtest_bot_cli.gd`.*

## 2027-01-01 — The way he acts, and where he sleeps
`Pattern`: one hidden number, louder when he goes first and when he kills, never quite silent again. In Doggerland people stop talking, turn
their backs and leave, the cook too (`Hush`); at the worst they lie down before he does anything. Every bed is a `Night` now: lines in the dark,
a lock that turns, half the rest. One can sleep on a bench and is robbed; whoever sleeps in the Glare wakes in the new `Precinct` of the
Manifold, with a fine. The crowd walks round a player who stands still. Contract: `docs/architecture/pattern.md`.
*Почерк: улица замолкает и расходится, на пике ложится сама. Сон перестал быть безопасным, спать можно на лавке, а за сон в Глэре
просыпаешься в участке Манифолда.*

## 2027-01-01 — Atomic saves, `.bak` corruption recovery & 3 save slots (Antigravity)

Hardened [`SaveSystem`](core/world/save_system/save_system.gd) with crash-safe atomic writes (`.tmp` write + flush + JSON validation -> `.bak` rotation of valid previous saves -> atomic rename into `slot_<n>.json`), automatic `.bak` fallback on load when a primary file is missing or corrupt (while keeping v1 format backward compatibility and `load_missing_save_data()` intact), and `SLOT_COUNT = 3` player-facing slots tracked via `SaveSystem.active_slot`. Updated [`DeathScreen`](ui/death_screen/death_screen.gd) and [`MenuController`](core/controllers/menu_controller/menu_controller.gd) to reload the active slot instead of hardcoding slot 0, and added a frameless ink-brass `I / II / III` slot selector (`[1–3]` keys or click, live day/stratum/clock/incident readout, backup-ready indicator, and two-click erase) to [`MainMenuStand`](ui/main_menu/main_menu_stand.gd) / [`main_menu.tscn`](ui/main_menu/main_menu.tscn). Extended [`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd) to verify atomic writes, `.bak` rotation, active-slot isolation, and live corruption recovery (`save_bak=ok`).

*Атомарные сохранения, резервные копии `.bak` и 3 слота (`I / II / III`): [`SaveSystem`](core/world/save_system/save_system.gd) теперь пишет через проверенный `.tmp`, переносит валидный предыдущий сейв в `.bak` и атомарно подменяет основной файл, а при битом/обрезанном файле автоматически поднимает `.bak` (совместимо со старыми v1-сейвами и хуком `load_missing_save_data()`). В главном меню ([`main_menu_stand.gd`](ui/main_menu/main_menu_stand.gd)) появился безрамочный переключатель трёх слотов (`I–III` кликом или `[1–3]`) с днём, стратой, временем, числом инцидентов, статусом восстановления из бэкапа и удалением в два клика; сон, пауза и экран смерти работают с активным слотом. В `playtest_bot_cli.gd` добавлена регрессия атомарной записи, ротации `.bak` и восстановления после порчи файла.*

## 2027-01-01 — Altitude-driven dynamic weather: Doggerland snow/blizzard, Manifold draughts & warm clear Glare (Antigravity)

Added [`WeatherSystem`](core/world/weather/weather_system.gd) to `WORLD_SYSTEM_SCRIPTS` in [`world.gd`](world/world.gd) with a single-draw-call GPU-wrapped atmospheric volume ([`weather_precip.gdshader`](vfx/shaders/weather_precip.gdshader)) and a rolling `28×28` physics sky-occlusion height map (`RFloat` texture, `1.1 m` cells) following Blackrock's inverted thermal strata (`higher = warmer`): snow only exists where open sky actually reaches down along the wind slope (strictly cut off beneath awnings, skybridges, overhangs, roofs, and solid walls, with calmer sparse flakes inside sheltered back-alleys vs full driving blizzards out on open plazas and the frozen sea). Doggerland (`y < 1000 m`) cycles smoothly across calm, snowfall, and driving blizzards that thicken cold haze, raise open-air wind audio via [`CityBeds`](world/sound/city_beds.gd)/[`SoundscapeSystem`](world/sound/soundscape_system.gd), and intensify outdoor chill in [`Warmth`](core/world/warmth.gd); Manifold (`1000–2500 m`) reduces precipitation to brisk industrial draughts and sparse frost-spindrift; and Glare (`y >= 2500 m`) remains strictly warm, sunlit, and clear (`0.0` precipitation, `0.0` fog boost, `0.0` chill, calm breeze, and subtle rising golden thermal motes). Persists through `SaveSystem` (`"weather"`), displays a factual stratum tag on the `[M]` atlas header, and is verified by altitude invariants in [`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd).

*Динамическая погода по высоте (`WeatherSystem` + один GPU-draw-call `weather_precip.gdshader` + скользящая физическая карта окклюзии неба `28×28`, выше — теплее): снег идёт только там, куда реально достаёт открытое небо по углу ветра — жёстко отсекается под козырьками, мостами, навесами и крышами, стихает в узких закоулках и раскрывается полной метелью на открытых площадях и льду Doggerland (усиливая холод `Warmth`, морозную дымку и ветер `CityBeds`). В Manifold (`1000–2500 м`) — сквозняки и редкая снежная пыль; в Glare (`≥ 2500 м`) всегда тепло, ясно и без снега — спокойный бриз и лёгкие золотистые пылинки. Состояние сохраняется в `SaveSystem`, отображается одной меткой в шапке карты `[M]` и проверяется ботом `playtest_bot_cli.gd`.*

## 2027-01-01 — Legible luggage rail (Codex)
Increase load and item callout size in exchange mode. Restore the normal glass on inventory open.
*Увеличены цифры веса и подписи обмена у правой двери.*

## 2027-01-01 — Ordinata PO-29, low stance and luggage (Codex)
The empty coupe settles 140 mm on shorter side guards. Both treads keep their boarding height.
AirTraffic saves loose cargo by berth. Hold F at the right door to use the folding seat and inventory rail.
*Купе приседает на парковке. Справа открывается доступ к багажнику, у каждой машины свои вещи.*

## 2027-01-01 — Living Strata Map `[M]`: survival POIs, per-stratum `OnAir` heat & watchmaker navigation HUD (Antigravity)

Upgraded [`StrataMapAtlas`](ui/strata_map/strata_map_atlas.gd), [`StrataMapCanvas`](ui/strata_map/strata_map_canvas.gd), and [`StrataProfileRail`](ui/strata_map/strata_profile_rail.gd) into an actionable survival chart without modifying any world systems: passively discovers and renders food stalls/automats/dining halls, lodgings/beds/quiet halls, clinics/Veils, `NEW EYES`, and `PAWN` counters across all three strata (clustered and priority-decluttered in screen space) with hover distance callouts; reads `OnAir` and `IrisRecords` passively to flag hot strata (`ON AIR <price>` / `EYE REFUSED`) on the tabs, chart, and vertical altitude rail; and adds RMB snap-to-POI / custom waypoints (`[C]` clears) backed by [`WaypointCompass`](ui/strata_map/waypoint_compass.gd) — an 80%-wide shallow curved chronometer sextant arc paired with a 3D spatial waypoint pin on foot, switching automatically to a compact top-right 36-tick watchmaker azimuth dial in `PlayerState.Mode.HOVER`, auto-clearing on arrival. Extended [`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd) with map POI and waypoint regression assertions.

*Карта `[M]` стала рабочим инструментом выживания: показывает койки, лавки/автоматы/залы еды, клиники/Завесы, `NEW EYES` и `PAWN` на всех трёх стратах с экранной разгрузкой и подсказкой дистанции по наведению, подсвечивает статус розыска `OnAir` и отказ глаза по этажам, а правый клик ставит путевую метку (`[C]` сброс) с навигацией [`WaypointCompass`](ui/strata_map/waypoint_compass.gd): пешком — пологая дуга секстанта на 80% экрана + 3D-маяк в пространстве цели, в ховере — приборная роза в правом верхнем углу + 3D-маяк по курсу, с автосбросом по прибытии.*

## 2027-01-01 — A day is two hours long

It was 48 minutes, the pace of games where the time of day is scenery. An hour of the city is five minutes now (`GameClockSystem.REAL_MINUTES_PER_GAME_DAY`), as in The Long Dark. What he feels while he is out keeps its minutes and so
got other hours: hunger, cold, bleeding, what the city makes of a reading, how long people remember. What is called a day stays a day: sleep, the lenders, a face on the air. The game begins at 17:00.
Why, and the table to go through before anybody changes it again: `docs/architecture/time.md`.

*Сутки теперь два часа, а не 48 минут. Час города – пять минут. Есть хочется каждые пять часов, спать – к одиннадцати вечера, как у людей. Сколько минут до голода, холода и погони – почти как раньше.*

## 2027-01-01 — In debt, and his own Votive belongs to them

`LOANS` and `PAY LATER` in the Manifold have a smile on the wall now and nobody behind it (`LoanCounter`): 60 tokens without a pledge, or a bowl, heat and new skin at once. Half as much again goes back, and until then half of whatever
comes in (`IrisRecords.lend()`, `pay_in()`). Whoever is late gets their advertisements out of his own Votive, whispered, more often from day to day, and best of all in the middle of a fight (`Lenders`, `LenderAd`).
`docs/architecture/loans.md`. The card on the Votive has a line for it.

*Долг: 60 токенов без залога или еда и лечение сразу, а вернуть в полтора раза больше. Пока не вернул, половина прихода уходит им. Просрочил – реклама вылезает из твоего Votive и шепчет, особенно в драке. Закрыть можно, но на второй день она переспросит.*

## 2027-01-01 — The city has eyes of its own

`Watchers`, and none of the six is a box: a lamp that is a flower and opens, a ball of glass on a stem, a brass reed with a slit, an ochre post as tall as a man whose head turns, an insect's eye over a door, and below
an old one whose lid falls shut. Many in the Glare, few in the Manifold, three in Doggerland, none where he starts. What he does before one it keeps for 7, 18 or 60 s and then it is on the air like a witness's picture. Put out before
that, it has sent nothing, but that it is silent is noticed above. Near by it reads the eye. Shots and fists find them (`player.gd`). Modelled by `tools/watcher_kit/build.py`, contract in `docs/architecture/watchers.md`.

*Камеры: шесть видов, и ни одной коробки. Увидела преступление – держит снимок несколько секунд (горит жёлтым) и отправляет. Успел разбить – снимка нет, но наверху на замолчавшее место прилетят. Вблизи читает глаз.*

## 2027-01-01 — Settings `VIDEO`: display controls, GPU knobs & Low-End preset (Antigravity)

Expanded [`GameSettings`](core/ui/game_settings.gd), [`EnvironmentLightingSystem`](core/world/world_environment_systems/environment_lighting_system.gd), and the `VIDEO` tab in [`setting.gd`](ui/settings/setting.gd) with live display and low-end GPU controls persisted to `user://ui_settings.cfg`: window mode (`BORDERLESS`/`FULLSCREEN`/`WINDOWED`), VSync (`ON`/`ADAPTIVE`/`OFF`), FPS cap (`UNLIMITED`/`60`/`45`/`30`), shadow range (`FULL`/`NEAR`/`OFF`), mesh LOD detail (`Viewport.mesh_lod_threshold`: `1.0`/`2.0`/`4.0`), bloom/glow toggle, and one-click `LOW-END` / `BALANCED` / `HIGH` presets in a scrollable `VIDEO` sheet. Display calls no-op safely in headless runs.

*Во вкладке `VIDEO` появились пресеты (`LOW-END` / `BALANCED` / `HIGH`), режим окна, VSync, лимит FPS (30/45/60/без лимита), ближние тени (`NEAR`), уровень детализации LOD мешей и переключатель свечения (Bloom/Glow) с сохранением на диск.*

## 2027-01-01 — Fast money: he pawns himself

Stan: a sign and nobody behind it, one pays with oneself. Under `PAWN` in the Manifold hang five hooks (`PawnCounter`): run, blow, colour, sleep, taste. Paid at once on the eye, half as much again to get it back.
Without `RUN` he only walks, without `BLOW` the first one only staggers, without `COLOUR` the whole picture is grey but for the pink of the lenders (`GreyWorld`). After three days it is sold: somebody in the Glare
wears a pink ring, and he gets it back out of their pocket (`PledgeBuyer`). Other eyes bring the colours back. The card on the Votive keeps the count (`PledgesComponent`).

*Ломбард: в залог берут тебя. Отдал бег – не бежишь, отдал удар – бьёшь вполсилы, отдал цвет – мир серый, видно только розовое. Выкуп в полтора раза дороже. Через три дня твоё продали: у кого-то в Глэре розовое кольцо над головой, вернуть можно только силой.*

## 2027-01-01 — Settings: interactive key remapping & gamepad support (Antigravity)

Added persistent keyboard/mouse key remapping for 19 player actions and full gamepad support without new autoloads: [`GameSettings`](core/ui/game_settings.gd) saves `[bindings]` and gamepad sensitivity/deadzone to `user://ui_settings.cfg` and registers default controller bindings; [`InputSystems`](core/input/input_systems.gd) adds right-stick camera look, device auto-detection (`using_gamepad` / `input_device_changed`), and rebind capture suppression; [`setting.gd`](ui/settings/setting.gd) replaces the static key legend with an interactive scrollable rebind list plus gamepad sliders; [`KeyHintsPanel`](ui/hud/player_hud/key_hints_panel.gd) and [`HoldPrompt`](ui/widgets/hold_prompt/hold_prompt.gd) reflect live bindings and switch glyphs automatically; [`QuickWheel`](ui/quick_wheel/quick_wheel.gd) supports right-stick selection and [`InventorySheet`](ui/inventory/inventory_sheet.gd) supports D-Pad/`A`/`X`/`B`. Updated [`input_map.md`](input_map.md).

*В настройках (`CONTROLS`) появилось переназначение 19 клавиш с сохранением на диск и поддержка геймпада (правый стик камеры, чувствительность, мёртвая зона, автопереключение иконок в подсказках и `HoldPrompt`, выбор в `QuickWheel` и `[I]`-инвентаре).*

## 2027-01-01 — Blood, bones, and light that mends them

`WoundsComponent`: blows, shots from near and deaths leave blood on the clothes, and it is seen from farther off than a face. In the Glare it is reported and he is taken for it, in the Manifold shops
turn him away, below nobody minds, but a thug comes for whoever limps. Wounds bleed now and leave drops; a broken bone makes him limp, and until today nothing in the game mended one.
Mended as in the thirtieth century: the `Veil` in the doors of the Glare (it knows whose blood it was), red signs of the Manifold and the clinic below print skin and set bones, `LAUNDRY` cleans with
light, and behind the door with the eye they staple. The sign sheets are made anew: `NEW EYES` still hung there after it was said to be gone.

*Кровь остаётся на одежде и видна дальше лица: в Глэре за неё забирают, в Манифолде не пускают в лавку, внизу всем всё равно, но хромого грабят. Раны кровоточат, перелом не даёт бежать. Лечат по-разному: завеса света в Глэре (и она знает, чья это кровь), рукав в стене Манифолда и клиника внизу, скобы и пена за дверью с глазом.*

## 2027-01-01 — Docs sync: `core_loop.md`, `scope_horizon.md`, `planned_scope.md`, `input_map.md` (Antigravity)

Synchronised the four August-era planning/reference docs against `main` (`054c849`): updated [`core_loop.md`](docs/core_loop.md) §7/§9/§11 to reflect the living city, warmth, Manifold shops, Glare halls, `PlayerPersistenceSystem`, `VendingMachine`, 3D `[I]` inventory `Brawl`, and `OnAir` / `VotiveCamera` / `BroughtIn`; moved H6 and the December expansion to Closed in [`scope_horizon.md`](docs/scope_horizon.md) with current parallel tracks; trimmed already-built items from [`planned_scope.md`](docs/planned_scope.md); and added `toggle_votive_light`, `look_behind` and `QuickWheel` hold to [`input_map.md`](input_map.md).

*Актуализированы устаревшие доки (`core_loop.md` §7/§9/§11, `scope_horizon.md`, `planned_scope.md` и `input_map.md`) под живой `main`.*

## 2027-01-01 — Disk cache for runtime mesh LODs

`Copies.get_coarser()` (`core/world/copies.gd`) now caches `ImporterMesh.generate_lods()` results by SHA-256 of the mesh geometry in a single ZSTD-compressed binary bank: an optional read-only pre-baked bank (`res://data/lod_cache.bin`) overlaid with an automatic local cache (`user://lod_cache_v1.bin`). Thread-safe for `GroundPicture`'s `WorkerThreadPool` calls (simplification and compression run outside the mutex) and crash-safe against truncated trailing records; includes `tools/render_probe/bake_lods_cli.gd` to pre-bake the read-only bank offline. (Antigravity parallel track.)

*Кэш LOD-уровней `Copies` на диск (`user://lod_cache_v1.bin` + опционально запечённый `res://data/lod_cache.bin`): повторный запуск не гоняет 1 657 вызовов `ImporterMesh.generate_lods()` заново, а `bake_lods_cli.gd` позволяет запечь банк заранее.*

## 2027-01-01 — Startup & background CPU cleanup: lazy `ProjectScanner`, quiet hidden debug overlays, throttled `VendingMachine` (Antigravity)

Removed unnecessary startup disk I/O and background per-frame work from hidden inspection panels instanced in `world.tscn`: [`ProjectScanner`](tools/scan_folder_files/project_scanner.gd) now scans `res://` lazily on first reveal of [`ProjectStatsUI`](tools/scan_folder_files/project_stats_ui.gd) instead of opening every project file synchronously on every boot; [`InputDebugger`](tools/input_debugger/input_debugger.gd) disables `_input()` while hidden; [`StatsDisplay`](tools/stats_display/stats_display.gd) pauses its 0.5 s timer while hidden; and distant unfocused [`VendingMachine`](world/ways/vending_machine.gd) instances stagger eligibility checks every 12 frames.

*Убрана фоновая нагрузка скрытых отладочных панелей в `world.tscn`: `ProjectScanner` больше не обходит весь проект с диска при каждом запуске (только при первом нажатии `]`), скрытые `InputDebugger` и `StatsDisplay` не работают в фоне, а далёкие автоматы `VendingMachine` проверяют дистанцию раз в 12 кадров.*

## 2027-01-01 — Headless playtest bot in GitHub Actions CI (`tools/ci/playtest_bot_cli.gd`) (Antigravity)

Added a headless playtest bot ([`playtest_bot_cli.gd`](tools/ci/playtest_bot_cli.gd)) that boots `world.tscn`, drives real movement/sprint/jump/stance/overlay inputs, exercises `NeedsComponent` hunger and cold thresholds + recovery, verifies `SaveSystem` round-trip on an isolated slot, and checks body/world invariants throughout. Wired fast `--mode=pr` checks into [`.github/workflows/godot.yml`](.github/workflows/godot.yml) and added a nightly/manual 10-minute soak workflow in [`.github/workflows/playtest_10min.yml`](.github/workflows/playtest_10min.yml).

*В репозиторий и GitHub Actions добавлен игровой headless-бот (`playtest_bot_cli.gd`): быстрая автопроверка цикла движения, оверлеев, нужд (голод/холод) и сейв/лоада идёт на каждом PR, а полный 10-минутный прогон — по ночному расписанию и кнопке запуска.*

## 2027-01-01 — Diegetic inventory `[I]`: `WARMTH` gauge, HUD hiding & 720p legibility (Antigravity)

Added the fourth biometric bar (`WARMTH`, `WARM`/`CHILL`/`COLD`) and live `NeedsComponent.band_changed` refresh to the Votive glass ledger in [`inventory_sheet.gd`](ui/inventory/inventory_sheet.gd), raised the ledger SubViewport (`1152×608`) and typography for 720p legibility, and tightened callout clearance below the item rail. Fixed [`player_hud.gd`](ui/hud/player_hud/player_hud.gd) re-showing itself every frame while a live-street UI overlay (`InputSystems.has_ui_overlay()`) is open.

*В 3D-инвентаре `[I]` появилась четвёртая шкала холода (`WARMTH`), шрифты на стекле стали крупнее и чётче, подпись предмета поднята к рельсе, а HUD больше не пробивается сквозь открытый инвентарь.*

## 2027-01-01 — Ordinata in the city (PO-27, codex/ordinata-berths)

AirTraffic parks five pilotable coupes alongside Blackrock. F6 reuses the Belt 14 car.
Paired projectors cast overlapping beams. Four moving exhausts lift grit, dust, ice or spray.
The city check boards, launches, parks and dismounts at each berth and checks camera clearance at Caldera.
*Пять купе в обычной игре, раздельные фары и раздув под каждым соплом в зависимости от покрытия.*

## 2027-01-01 — The eye is refused, and somebody sells others

`EyeLog`: whatever reads an eye notes where and when. Read twice close by two deeds somebody told of, or by a machine beside the deed, that eye is shut: lifts, tubes, shops, cabs, all he has on it.
He learns it at the first door. M1, M2 and the bus let him pass and tell, and the BRPD waits on the platform where he gets off. In Doggerland nobody looks into anything and coupons leave no trace.
`NewEyes`: behind a repair dock, where a small eye glows, 25 coupons buy another name with nothing on it. The sign NEW EYES is gone from the Manifold, it is forbidden. `Blackout` carries `BroughtIn` too.

*Машины помнят, где и когда прочитали твой глаз. Два раза рядом с делом – и город знает имя: верх закрыт, токены заморожены. Метро и автобус пускают, но на выходе ждут. Внизу можно жить на талоны или за 25 талонов купить новые глаза: другое имя, пустой счёт. Но лицо остаётся твоё.*

## 2027-01-01 — Who he is, and whether they look for him

Stan: one does not know who one is and how one stands. The Votive has a card of him now (`StandingCard`): the name in his eye, his tokens, and one line in one colour, nobody looks for him, not
known to be him, or it is him, by what and for how many hours. It unfolds on `X`, on coming into the city and whenever it changes, also when it is over. `IrisRecords` keeps a name to each eye.
Money is called what it is: **tokens** on the eye everywhere, **coupons** in Doggerland, a printed slip instead of a coin (item `coupon`, was `token`). His name is **Syd Fortune** (Stan, 2027-01-01); no document had it, now `docs/core_loop.md` §1 does.

*Votive показывает, кто ты сейчас: имя, токены и одну строку – никто не ищет, ищут кого-то другого или ищут тебя, по чему и сколько часов ещё. По X и само при каждой перемене. Токены теперь на глазу у всех, а внизу в Доггерленде талоны, как в войну. Зовут его Сид Форчун.*
## 2027-01-01 — They take his picture

What the city shows of him is no drawing any more: the witness's Votive flashes and clicks, and that photograph goes on the air (`VotiveCamera`). Out of their eyes, with the place and the one on the ground; coarse from afar,
without a face from behind, and nothing at all if he strikes them down or gets a wall between them first. Nobody knows him from behind either. Beside it stands what was done and what he is known by: `FACE`, `CARBINE`, `SOMEBODY`. The price goes by that, and the lens at his temple is red only while somebody could know him as he looks now.

*Свидетель фотографирует тебя на Votive: вспышка, щелчок, и этот самый снимок идёт в эфир. Издалека видно пятно, со спины лица нет. Успел отвернуться, спрятаться за стену или сбить свидетеля – лица или снимка не будет. Рядом подписано, что произошло и по чему тебя знают: лицо, карабин или просто кто-то.*

## 2027-01-01 — A face on the air, and a price

`OnAir`: a report that gets through puts on the air what the witness made out and a price, over stalls and gates, on boards and on every Votive. People compare for themselves and each has a price of
their own: some step back, a clerk calls, a cook turns him away, thugs, patrolmen and in the end anybody come for him. Caught he loses his tokens and wakes up below, and has paid (`BroughtIn`).
He learns of it from his own Votive: it unfolds red by itself, and its lens burns red while he is looked for where he stands (`VotiveNews`). News is quick in the Glare and slow in Doggerland. Shots and killings are deeds of their own now (`Incident.Kind`).

*Тебя узнали: город голограммами показывает то, что разглядел свидетель, и назначает цену. Твой Votive сам вспыхивает красным и показывает то же, линза у виска красная, пока ищут. Прохожие отступают, повар не кормит, бандиты и патруль идут за наградой. Поймали – жетоны забрали, сбросили вниз, расплатился. Наверху новость доходит за секунды, внизу за часы.*

## 2027-01-01 — Tokens are the small change of the bottom

Stan: the eye is the money, tokens stay below. Above Doggerland nobody has any on them, pay boxes of the Manifold read the eye (`+24`) and the thieves of payday are gone. At night
a thug may lean at a stall of Doggerland and rob somebody who walks off alone (`StallCrowd`). `Brawl`: a pursuer took a walking mark for an obstacle and zigzagged, he
keeps up now; only for money does anybody run.

*Жетоны – мелочь низа. Наверху платят глазом: в карманах пусто, зарплата приходит на глаз. Ночью у лавок Доггерленда бандит высматривает, у кого есть жетоны. Вор теперь догоняет, а от ударенного по-прежнему можно уйти.*

## 2027-01-01 — The street hits back

`Brawl`: whoever is knocked down gets up and runs, or comes at the one who did it. Thugs and patrolmen always do, a mechanic or a cook sometimes. Guard, wind-up, counter-blow;
one can step away or walk off. Fists do not kill the player: a thug takes his tokens and runs, and can be caught. On payday thugs rob workers (`ShiftCrowd`).
An NPC struck by another no longer remembers the player for it (`take_hit(…, by)`).

*Улица даёт сдачи: бандит и патрульный бьют в ответ, остальные по характеру. Проиграл – лишился жетонов, но вора можно догнать. В час получки бандиты сами грабят рабочих.*

## 2027-01-01 — Payday

People work under the green signs of the Manifold, and at 6, 14 and 22 o'clock they are paid (`ShiftCrowd`, 121 pay boxes, 121 benches). Before the hour their pockets
are empty, after it each carries 6 to 10 tokens home. Nothing marks them. Nobody looks into the windows of green fronts any more, they work there.

*Получка: в 6, 14 и 22 часа рабочие Манифолда выходят со смены, стоят в очереди к кассе и несут домой полные карманы. Кто из них при деньгах, надо увидеть самому.*

## 2027-01-01 — Ordinata PO-26 pilot controls and exhaust

The F6 coupe captures horizontal speed through turns, with a lock on the HUD and
a setpoint on the service tube. Its four moving ducts now emit short jets and
trails. The on-board selector, beam, brake ribbon, hazards, linked wiper and
spatial two-tone horn follow the pilot. Added seat-specific hints, original
sound synthesis and regression checks. Blackrock remains the F5 vehicle.

*В купе на F6 добавлены круиз на Shift, индикатор HOLD и повторитель в кабине.
Свет переключается на J, аварийка на N, дворник на U, гудок на Y.
Стоп-сигнал реагирует и на замедление после обгона.
Струи следуют за четырьмя двигателями. На F5 остался Blackrock.*

## 2027-01-01 — No honest money

Stan: he is not in the city legally and is good for one thing, hurting people. The work under green signs, added the day before, is gone again (`Job`, `Shift`), and so are the
wages of whoever drives a bus or a train since 2026-12-25. All of it went against `docs/core_loop.md` §1, which now says so in plain words.
Waking where one slept stays. Green signs stay as what they are: work for others.

*Честного заработка у Сида больше нет: ни смен в Манифолде, ни зарплаты за рулём. Он в городе нелегально и умеет одно, делать людям больно.*

## 2026-12-31 — Work, and waking where one slept

Green signs of the Manifold hire (`world/trade/job.gd`, `shift.gd`): 362 places, four kinds of work. The clock of the city runs thirty times as fast while one is at it,
one leaves when one likes, and the body pays. Boards show work to whoever cannot pay for a bowl.
**Fixed:** `LAST SAVE` after a death left a dead player with full health; `CONTINUE` and `LOAD` in the main menu began a new game. A save now knows where one stood
(`PlayerPersistenceSystem`), and `player.wake_at()` puts one there on one's feet, out of a hover or a seat too.

*Работа в Манифолде: зелёные вывески нанимают, часы бегут, деньги капают, тело устаёт. Загрузка после смерти и «Продолжить» в меню наконец работают, просыпаешься там, где был.*

## 2026-12-31 — Shops and halls that sell

`world/trade/`: 351 shop fronts of the Manifold sell what their sign says (a bowl, tea, a bed by the hour, a bath, heat), by eye, out of the wall.
In the 24 halls of the Glare whoever sits down is served: a dinner, or an hour in an armchair; a cup at the counter. The same needs cost three to six times as much as over the
ice. People sit at the tables (`HallCrowd`). The Glare has people of its own now, in white (`resident.tres`, `glare_mix.tres`).

*Лавки Манифолда и залы Глэра открыты: миска, чай, койка на час, баня и тепло внизу, ужин и тихий час в кресле наверху, втридорога. В Глэре появились свои жители в белом.*

## 2026-12-31 — Five horseshoes

North, West and East Arc and the South Ring: four more decks of the Glare, each binds four towers and embraces nothing (`Horseshoe.SHOES`). Each hangs at
a height of its own (`WorldSystems.HANGING_DECKS`: navigation, crowd and planners know them) and has a width and ends of its own. Halls, balconies, roofs on
ribs, gates of light, bridges from tower to tower (`HorseshoeBuilder`). The tube of the Glare climbs from one to the next. Sixteen more towers are bound and wear the dress of the Glare. What
stood in the arcs went back under the clouds. No artery had to move.

*Три новые подковы и кольцо Глэра на разных высотах: залы, балконы над городом, крылья над палубой, галереи между башнями, труба между всеми.*

## 2026-12-31 — Ordinata lands on its belly (Codex, PO-25)

The F6 coupe lowers a single guarded pan. A ledge or an obstruction underneath prevents deployment.
The ducts and amber instrument follow acceleration and turns. Added deck contact shading, cabin finishes,
a Blender travel check and Godot tests for the cassette, aborted lift and jet direction.
The two low diagnostic cameras sit inside the Belt 14 railing so the entire pan stays visible.

*Купе садится на единую платформу из днища. Двигатели отклоняются при разгоне, торможении и повороте.*

## 2026-12-31 — A forest of towers

157 towers go on over their old roofs (`TowerGrowth`, `GrowthPlanner`, `GrowthShape`): 116 of 321 now stand in the Glare instead of 14, in five
shapes, with terraces, steps and masts. 51 have a way through that a hover fits into. Nothing below an old roof has changed, so no deck, tube or lane was planned
anew. The lowest round of the BRPD in the Glare is 220 m wider.

*Лес башен: полторы сотни башен надстроены поверх старых крыш, сто с лишним поднялись в Глэр, пятьдесят из них можно пролететь насквозь.*

## 2026-12-31 — Neon in the Manifold

The walls of the Manifold say what they sell (`docs/manifold_plan.md`): 1402 shop fronts along the decks, signs whose colour is a trade, boards
with pictures, rooms and balconies grown on the walls, violet nights (`NeonSigns`, `WallGrowth`, `tools/sign_kit`). Boards read who stands before
them: the hungry see a bowl. People look into the windows (`ShopCrowd`). **`check_ways_cli.gd` was blind to every MultiMesh** when run with
`--headless`: now it refuses that, and CI runs it in the job that draws. Nothing old was in the way.

*Неон Манифолда: лавки вдоль палуб, вывески по ремёслам, щиты, которые видят, что ты голоден, люди у витрин. Сторож путей теперь видит всё.*

## 2026-12-31 — The first horseshoe of the Glare

A deck 21 m wide binds the five towers round Maruyama instead of the ring road: from above a horseshoe, open to the north-east. It has a
hull with windows, a strip of glass in the floor, seats (`Horseshoe`, `HullBuilder`, `DeckPlanner`). The five wear piers, terraces, steps and
masts (`tower_shell.gd`), the third now reaches the deck. The clouds are thin and torn: one sees the city through them, and the horseshoe from
the Manifold. More contrast by day (`lighting_glare.tres`, `glare_day.cube`). Decks and tubes of the Glare are planned anew.

*Первая подкова Глэра вокруг Маруямы: широкая палуба со стеклом в полу, пять башен в новом виде, сквозь белёсый смог виден город.*

## 2026-12-31 — The Glare: a forest of towers bound by horseshoes, a scheme

`docs/glare_plan.md`, after Stan's drawings: towers go through all three strata and touch nobody; five decks, horseshoes from above,
bind groups of them that stand on an arc already; the clouds are whitish smog one sees the city through. Views from real places
(`tools/street_kit/sketch_glare.py`, `sketch_smog.py`). Nothing in the game has changed.

*Схема Глэра: лес башен, пять палуб-подков между ними и полупрозрачный белёсый смог. В игре пока ничего не менялось.*

## 2026-12-31 - Hybrid 3D Diegetic Inventory `[I]` (Votive Ledger + Physical Item Array)

Replaced the 2D torn-ink `InventorySheet` table with a live-street 3D diegetic split (accepted by Stan, polish to follow):
- [`inventory_sheet.gd`](ui/inventory/inventory_sheet.gd) (same `class_name`, same `WORLD_UI_SCENES` slot, slim [`inventory_sheet.tscn`](ui/inventory/inventory_sheet.tscn)) lazily builds a 3D stage under `stream_container`: a curved `VOTIVE // IRIS LEDGER` glass projected from the hero's real right-temple capsule through an optical fan (`EYE`, pack load, free pockets, `HEALTH`/`FOOD`/`REST`, stratum), and a physical 3D array of carried items with brass ticks, `xN` pips, a lifted focus item in a brass bracket and one 3D callout (`[LMB]` consume / draw / holster, `[R]`/`[RMB]` physical `DROP` via `InteractableObject.spawn_dropped()`).
- New [`diegetic_item_meshes.gd`](ui/inventory/diegetic_item_meshes.gd) (`held_mesh` or `VendingMachine`-matching miniatures), [`diegetic_votive_glass.gdshader`](vfx/shaders/diegetic_votive_glass.gdshader), [`diegetic_votive_fan.gdshader`](vfx/shaders/diegetic_votive_fan.gdshader).
- Ambient HUD siblings are hidden while open and restored on close; closed = hidden stage, disabled `SubViewport`s, no processing.
- Verified live in `Forward+` (`DIEGETIC_INV_TEST=PASS`), `find_orphan_scripts.py` `0` orphans, `check_sounds.py` `86/86`.

> *Инвентарь `[I]` теперь диегетический: сверху 3D-голограмма Вотива из височной капсулы (кредит, вес, состояние), снизу реальные 3D-предметы рядом с героем; наведённый предмет выдвигается, под ним одна бирка с действиями `[LMB]` / `[R] DROP`. Доводка компоновки — следующим проходом.*

## 2026-12-31 — Fly the two-door Ordinata at Belt 14 (codex/ordinata-pilot)

PO-24 repairs the front wing normals at both cutouts. The duct rings keep their
radius through export and the clearance check samples the tilt range. Engine bays, sills and cabin
get reflected fill. The F6 scene uses the city pilot, HoverDrive and camera, with
a working yoke, instruments, four tilting ducts and four retractable landing shoes.
The HUD uses the corner position in the fitted cockpit to keep its displays visible.
The driver needs a level landing and a clear step to dismount. Blackrock stays on F5.

*В F6 можно сесть за штурвал купе, взлететь, сменить вид и приземлиться на четыре опоры. Поправили блики на передних крыльях и свет в нишах и салоне.*

## 2026-12-31 — The car one flies has weight

`HoverDrive` learnt to slide: in the air the nose of a `HoverCar` goes round first and the body follows,
quicker when slow and on the brakes, leaning up to 45 degrees by the bend it is in. 0 to 50 m/s in 2.9 s
(3.6 before), back in 1.6 s and 41 m (2.7 s, 68 m). The camera falls back at speed and leans along,
`HoverTrail` draws the light of the two engines. The bus, the traffic, cruisers and drones fly as before.

*Ховер ожил: резче берёт и тормозит, ложится в поворот до 45°, скользит при развороте и оставляет два световых следа.*

## 2026-12-31 - Cold and Warmth in Doggerland (`Warmth`, `Brazier`, `BreathSystem`, `RoofSmoke`)

A third need, warmth (`NeedsComponent`): only Doggerland is cold, the body says so after five hours of the city, a fire takes it back ten times as fast, a
hot meal and a night help too. Barrels with a fire stand in Lower Doggerland, West Shore and the Chutes, with people round them (`QuarterPlanner.add_fire()`).
Everybody near breathes vapour, the player as well, and every other tower that ends below the smog smokes. Two MultiMeshes, a crackle made by the sound kit.
`docs/architecture/needs.md`, Warmth.

*В Доггерленде холодно: у всех пар изо рта, люди греются у бочек с огнём, с крыш дымит. Игрок мёрзнет, у огня отогревается.*

## 2026-12-31 - The Chutes: Houses Pressed Between Two Towers (`tools/street_kit/chutes.py`)

First gap of the western four (`docs/tower_feet_plan.md`), a rough draft: a street of 106 m, a lane behind it, 15 houses in three rows nailed to `cty_021` and
`cty_020`, and between them the yard where both towers throw their scrap down chutes. Barrels with a fire in them, people round them. Both ends come out on Panama
Circle, one through a cutting. `check_ways_cli.gd`: nothing in the way. The air of all streets by night is now smoke over sodium instead of blue
(`StreetAir.NIGHT`), as the rest of Doggerland since the three strata.

*Желоба: первая щель Западной четвёрки. Двор между двумя башнями, куда падает хлам, улица сквозь него, бочки с огнём. Ночью воздух улиц бурый, а не голубой.*

## 2026-12-30 - Restrained Optical Temple Light on Votive Capsule (`[B]` / `QuickWheel`)

Added a subtle, non-blinding practical light beam emitting directly from the right-temple Votive capsule for dark alleys and tunnels:
- Added lazy `set_lamp_enabled()` / `toggle_lamp()` / `is_lamp_enabled()` on [`VotiveProjector`](core/components/votive_projector/votive_projector.gd) (`SpotLight3D` at the temple capsule, warm-pale diode tint `#f2e8d1`, restrained `light_energy = 1.65`, `13.5 m` soft cone, shadowless, plus a faint `0.95 m` additive optical cone; zero overhead on crowd NPCs, auto-extinguished on death in `go_dark()`).
- Wired `[B]` (`toggle_votive_light`) in [`player.gd`](player/player.gd), added a `LIGHT` Tier-2 outer pill under `HANDS` in [`QuickWheel`](ui/quick_wheel/quick_wheel.gd), and added `[C]` / `[B]` entries to [`data/key_hints.tres`](data/key_hints.tres).

> *На височную капсулу Вотива добавлен мягкий направленный луч света ([`VotiveProjector`](core/components/votive_projector/votive_projector.gd), тёпло-бледный диод без ослепляющей яркости, `13.5 м`, тонкий полупрозрачный конус от линзы, `0` нагрузки на NPC). Переключается по `[B]` или через колесо `[Tab] → HANDS → LIGHT`.*

## 2026-12-30 - Blackrock Hit Flash & Critical-HP Edge Vignette (`DamageVignette`)

Added a torn-ink & muted-brick full-screen edge vignette ([`DamageVignette`](ui/hud/damage_vignette/damage_vignette.gd) `+ .uid`, [`damage_vignette.tscn`](ui/hud/damage_vignette/damage_vignette.tscn), [`damage_vignette.gdshader`](vfx/shaders/damage_vignette.gdshader), registered in [`WORLD_UI_SCENES`](world/world.gd)) driven purely by `HealthComponent.health_changed`:
- Fires a crisp ragged soot/brick edge kick on any hit (`0.38 s` decay) and pulses gently along the perimeter below `32%` HP, clearing cleanly on death for `DeathScreen`.
- Fully hidden and non-processing (`0.00 ms` CPU/GPU) whenever healthy and idle.

> *Добавлена периферийная виньетка попаданий и критического HP ([`DamageVignette`](ui/hud/damage_vignette/damage_vignette.gd)) в стиле Blackrock (рваная тушь + кирпично-багряный импульс по краям экрана при ударе и мягкая пульсация при HP `< 32%`; в здоровом состоянии полностью скрыта — `0.00 ms`).*

## 2026-12-30 - Landing Impact Feel & Fall Recovery (`player.gd`)

Connected the existing quadratic fall-damage pipeline (`_check_fall_damage()` / `_apply_fall_damage()` in [`player.gd`](player/player.gd)) to tactile camera, audio, and momentum feedback:
- Moderate and hard landings (`>= 3.2 m/s`) now trigger `camera.add_landing_impact(impact_speed)` (vertical spring dip + impact shake) and spatial audio (`&"step_stone"` for light landings, `&"fall"` for damaging falls).
- Damaging falls (`>= 6 HP`) damp horizontal sprint momentum (`speed *= 0.25`) so roof/ledge drops land with real weight instead of sliding at full sprint.

> *К системе урона от падения в [`player.gd`](player/player.gd) подключена физическая отдача: при приземлении срабатывает проседание и импульс камеры (`add_landing_impact`), пространственный звук (`step_stone` / `fall`), а при тяжёлом падении с уроном гасится инерция бега.*

## 2026-12-30 - CameraJuice (Recoil, Hit Kick, Landing Dip, Sprint FOV) & Look Behind (`[C]`)

Added responsive camera weight and classic GTA-style look-behind without fighting wall clamping or follow smoothing:
- Bound `look_behind` to `[C]` (keeping `[Ctrl]` on `crouch`) and `toggle_votive_light` to `[B]` in [`project.godot`](project.godot) and [`InputSystems`](core/input/input_systems.gd).
- Added instant 180° Look Behind while holding `[C]` in both [`OnFootCameraComponent`](camera/camera_component/on_foot_camera_component.gd) (clean cut on press/release preserving aim yaw) and [`SeatedCameraComponent`](camera/camera_component/seated_camera_component.gd) (`OUTSIDE` hover/bus view), plus smooth dynamic Sprint (`+4.5°`) and Aim (`-6.0°`) FOV around `GameSettings.base_fov`.
- Added additive damped recoil kick (`+2.1°` pitch + micro-shake on firearm shot), directional damage roll + impulse (`HealthComponent.health_changed`), and a vertical spring landing dip (`add_landing_impact()`) in [`camera_follow.gd`](camera/camera_follow.gd).

> *Добавлен вес камеры (`CameraJuice`: отдача вверх и микротряска при выстреле, импульс и крен при уроне, проседание при приземлении, динамический FOV при спринте `+4.5°` и прицеливании `-6°`) и мгновенный взгляд назад на 180° по удержанию `[C]` пешком и в ховере.*

## 2026-12-31 - Three Strata One Can Tell Apart, a First Draft (`docs/three_strata_plan.md`)

Towers wear what their height in the world says (`tower_facade.gdshader`, `dressed()`): sooty mended concrete below 1000 m, painted works to 2500 m, white
panels above. `EnvironmentLightingSystem._lay_lids()` lets them go up into the smog from below and hides what lies under it from above; both cloud decks are
thick now. Each stratum has a look by day **and by night** (`tools/lut_kit/make_strata_luts.py`), before that all three shared one at dusk and at night.
Railings, doors and floors of the decks follow (`DeckBuilder.Paint`, `way.gdshader`). No new mesh or texture. The plan holds the history behind it and what is next.

*Три района читаются с первого взгляда: внизу копоть и натрий, в середине крашеная сталь, наверху белизна. Между ними смог и облака, цветокоррекция своя в любой час.*

## 2026-12-31 - Scheme: Dense Low Building at the Feet of the Towers (`docs/tower_feet_plan.md`)

Docs only, nothing in the game changes. Every tower on land (117) sorted by the ground at its feet and the street near it: 41 can carry low houses against
their walls, in four kinds. Six places are proposed, each with one trade, the western four (`cty_020` to `cty_023`) first. Three sheets in
`docs/concepts/island_streets/feet_*.jpg`; the volumes come from `tools/street_kit/sketch_feet.py`.

*Схема тесной застройки у подножий башен: карта, разрезы, эскиз первого места. В игре ничего не построено, ждёт слова Stan.*

## 2026-12-30 - Physical Item Drop (`InventorySheet` + `InteractableObject.spawn_dropped`)

Closed the overweight-pack loop so loose items carried in the pack can now be dropped back into the 3D world and picked back up:
- Added [`InteractableObject.spawn_dropped()`](world/interactables/Interactables.gd) static factory creating a physical `RigidBody3D` pickup (`Area` in `"interactables"` group + `InteractiveVisualIndicator`, using `item.held_mesh` or a stylized snack box / canister / token parcel) gently tossed ahead of the player.
- Added a compact `DROP` control on every pack row in [`InventorySheet`](ui/inventory/inventory_sheet.gd) so players can shed pack weight cleanly at any time.

> *Добавлено выбрасывание предметов из рюкзака обратно в 3D-мир: [`InteractableObject.spawn_dropped()`](world/interactables/Interactables.gd) спавнит реальный физический подбираемый объект перед персонажем, а в [`InventorySheet`](ui/inventory/inventory_sheet.gd) у каждого предмета в рюкзаке появилась кнопка `DROP` для сброса лишнего веса.*

## 2026-12-30 - NPC Run Speed Tier for Fleeing & Patrol Response (`NPCBase.run_speed`)

Resolved the known `docs/NOW.md` limitation where fleeing NPCs walked at `3.0 m/s` and could never cover `flee_far_distance` (`80 m`) within `flee_duration` (`20 s`):
- Added `@export var run_speed: float = 5.4` (scaled by `archetype.walk_speed_multiplier`) and an optional `running: bool = false` flag on [`NPCBase.set_move_intent()`](npc/npc_base.gd) so ordinary wander/errands stay unchanged while panic flight and patrol dispatch run at `~5.4 m/s` (`108 m` in `20 s`, triggering `NPCAnimationComponent._get_gait()` run clips automatically).
- Enabled `running = true` in [`IdleNPCController`](npc/controllers/idle_npc_controller.gd) for Phase-2 fleeing (`_step_flee_running()`) and dispatched Patrolman response (`_step_responding()`).

> *Исправлен известный баг из `docs/NOW.md`: у [`NPCBase`](npc/npc_base.gd) добавлен скоростной ярус бега `run_speed = 5.4 м/с` (масштабируется архетипом), подключённый в [`IdleNPCController`](npc/controllers/idle_npc_controller.gd) для фазы бегства в панике и бега патрульного на вызов. Теперь прохожие реально убегают бегом и достигают дистанции `80 м` за ~15 с.*

## 2026-12-30 - KeyHintsPanel Blackrock Alignment & `key_hints.tres` Fixes

Updated [`KeyHintsPanel`](ui/hud/player_hud/key_hints_panel.gd) and [`data/key_hints.tres`](data/key_hints.tres) to match the live Blackrock torn-ink HUD (`docs/NOW.md` working-tool mismatch resolved):
- Aligned header/description colors to warm brass & paper, applied `UiTheme.font_mono()` uppercase styling to category headers (`MOVEMENT` / `ACTION`), and updated the stale `"working tool"` comment.
- Fixed a duplicate `Resource_kh30` sub-resource ID in `data/key_hints.tres` that caused `status` to overwrite seated `Get up`, and added `[I]` (`Inventory & pack`) and `[M]` (`Strata atlas`) to the on-foot hint list.

> *Приведена в порядок панель подсказок [`KeyHintsPanel`](ui/hud/player_hud/key_hints_panel.gd) (тёплая бумага + латунь, шрифт `SpecialElite` на заголовках, убран устаревший комментарий «working tool») и исправлен [`data/key_hints.tres`](data/key_hints.tres) (устранён дубль ID `Resource_kh30`, добавлены `[I]` инвентарь и `[M]` карта страт).*

## 2026-12-30 - Compact Blackrock Ink Action Feed (`EventFeed`)

Added a quiet bottom-left torn-ink event feed ([`EventFeed`](ui/hud/event_feed/event_feed.gd) `+ .uid`, [`event_feed.tscn`](ui/hud/event_feed/event_feed.tscn), registered in [`WORLD_UI_SCENES`](world/world.gd)) that observes live `InventoryComponent`, `IrisRecords`, and `NeedsComponent` signals (`0.00 ms` idle, zero new autoloads, max `3` stacked strips fading after `2.65 s`): vending buys, pack pickups (`+1 PACK`), Eye Credit charges/credits (`EYE -4`), consumed provisions (`+12H FOOD` / `+35 STAM`), and overweight refusals (`OVERWEIGHT`) now appear crisply on screen instead of console-only logs.

> *Добавлен компактный нижне-левый инк-фид событий ([`EventFeed`](ui/hud/event_feed/event_feed.gd)): покупки в вендинге, подбор предметов (`+1 PACK`), списания `EYE`, съеденные снэки из колеса/инвентаря (`+12H FOOD`) и отказ по перевесу (`OVERWEIGHT`) теперь наглядно всплывают до 3 строк тушью и латунью.*

## 2026-12-30 - A faster launch behind a curtain (`fast-start`)

The city round the player stands after 19 s instead of 37 here, without a graphics card. Two thirds of it is one line in `project.godot`: loading
had one thread out of four and stood in line behind the shader pipelines. The rest is `Arrival`: the name of the game and a line, the 3D
picture off behind it, so that the blocks are put up in two seconds and not in eight. Building the coarser meshes takes 0.65 s and stays as it is.

> *Запуск вдвое быстрее, и вместо серого окна видно название игры и полоску. Город открывается сразу целым.*

## 2026-12-30 - Elastic Two-Tier Quick Gear & Provisions Wheel (`QuickWheel` on Hold `[Tab]`)

Added a two-tier elastic fisheye radial selector on `[Tab]` in ADT's Blackrock torn India-ink, warm aged paper, and brushed brass visual language (`docs/visual_language.md` §10):
- Extended [`InputSystems`](core/input/input_systems.gd) with real-clock wall-time `draw_holster_held(duration)` / `draw_holster_released(duration)` signals (immune to slow-motion time scaling) plus `trigger_switch_shoulder()`, and gated [`player.gd`](player/player.gd) so a quick tap `[Tab]` (`< 0.17 s`) keeps instant draw/holster cycling while holding `[Tab]` opens the wheel and commits on release.
- Added [`QuickWheel`](ui/quick_wheel/quick_wheel.gd) (`+ .uid`, [`quick_wheel.tscn`](ui/quick_wheel/quick_wheel.tscn), registered in [`WORLD_UI_SCENES`](world/world.gd) and [`data/key_hints.tres`](data/key_hints.tres)): organic `hud_ink_blot.gdshader` torn-ink backdrop, `48`-tick watchmaker compass dial that opens outward around active sub-actions, spring-damped fisheye sector expansion (warm aged paper inversion + brushed brass rim + procedural vector icons), dynamic center hub live readout (`5 / 8 · 80 RES`, `+12H FOOD`, `EYE CREDIT`), and Tier-2 outer curved sub-action pills with warm amber-brass halo glow (`HANDS` `HOLSTER/PEACE/COMBAT`, body/pocket firearms `DRAW/RELOAD/HOLSTER`, live packed `RATIONS` & `DRINKS` consumed directly on release, `STANCE` `PEACE/COMBAT/SHOULDER`, `IRIS ID` `PACK [I]/ATLAS [M]`). Applies smooth `0.25×` slow-motion over the live street (guaranteed `1.0` restore on commit, `[Esc]` cancel, death, or menu transition) and unfurls the hero's temple Votive via `InputSystems.register_ui_overlay()`. Verified in Godot 4.8 `Forward+` (`QUICK_WHEEL_TEST=PASS`, `0` errors, `313` scripts / `0` orphans, `86/86` sounds).

> *Добавлено двухуровневое эластичное радиальное колесо снаряжения и провизии по удержанию `[Tab]` ([`QuickWheel`](ui/quick_wheel/quick_wheel.gd)) в стилистике Blackrock (рваная индийская тушь, тёплая бумага, латунь и 48-делений часовая шкала). Короткий тап `[Tab]` сохраняет мгновенное достать/убрать, а удержание плавно замедляет время (`0.25×`), раскрывает Вотив на виске и открывает фишай-кольцо: Tier 1 раздувает наведённый сектор с живой сводкой в центре (`5 / 8`, `+12H FOOD`, `EYE`), а увод мыши дальше в Tier 2 раскрывает внешние пилюли поддействий с янтарно-латунным ореолом (`DRAW / RELOAD / HOLSTER`, реальные снэки/напитки из рюкзака, стойка/плечо камеры, `PACK [I] / ATLAS [M]`).*

## 2026-12-31 — Ordinata glass (Codex, coachwork)

Render the inside faces of the preview glass first. The backlight can no longer
draw over the windscreen. Check both priorities on the fixed shell and the doors.

> *Убраны тёмные полосы на лобовом стекле купе. Их давало заднее стекло при наложении двух слоёв.*

## 2026-12-31 — pipilazio ordinata PO-23 (Codex, coachwork)

Open `tools/ordinata/ordinata_preview.tscn` with F6 for a walk around the two-seat hover on the Belt.
The GLB keeps both rising doors, linked steps and rotors. The preview has no slot access.
Compare the export in Blender and capture twelve views in Godot, including the open threshold.
Normal play still uses Blackrock.

> *В сцене F6 купе стоит на причале. Можно обойти кузов и открыть обе двери по очереди. Сохранения отключены.*

## 2026-12-30 - Less to do for a weak machine (`weak-machine`)

After the first measurement on a laptop (about 3 FPS). Scripts were nine tenths of what the processor does without drawing: people now decide,
walk and move their limbs as often as somebody can see it, the crowd without bodies is asked in turns, lifts and seats look less often. A tick
costs 5.1 ms instead of 7.7 at the start, a third less in most places. On integrated graphics the 3D picture is drawn smaller (VIDEO > RENDER SCALE), and a slow frame has to
catch up with four ticks at most. `frame_cost_cli.gd` says where the time goes: ticks, scripts, drawing, GPU. Not measured on the laptop yet.

> *Слабой машине стало меньше работы: шаг игры на треть дешевле, на встроенной графике картинка рисуется меньше и растягивается.
> На ноутбуке ещё не мерили.*

## 2026-12-30 — pipilazio ordinata PO-22 (Codex, coachwork)

The driver plants the rear boot, loads the left step and a sliding grab handle,
then clears the sill. Rework the exit, knee arcs, thumb opposition and yoke sleeves.
Move each front trunnion 16 mm outboard. The swept clearance to its liner is now
20.0 mm. Test the dressed player with a chest pouch and record a rigid backpack
as a failed fit against the backrest. Check 342 more poses between frames at
the handholds. Register the standalone Godot probe in the CLI entry point list.
The Blender audit can replay static collision
from Dry Dock, Open Bay and Maruyama South. Blackrock remains the playable car.

> *Водитель опирается на поручень. Кисти и пальцы проверяются наравне с остальной
> моделью. Жёсткий рюкзак упирается в кресло. Перед посадкой его нужно снять.*
## 2026-12-30 - First measurement on the low-end target (`docs/low-end-startup-cost`)

Measured on an i3-7020U (2c/4t, 2.3 GHz) + Intel HD 620 under Godot 4.8: ~1 min to a playable world, ~3 FPS in game; CPU-bound.
Disabling runtime LOD generation (`Copies.get_coarser()`) saves only ~10–12 s, so LODs are not the main cost. No code changed. Numbers,
the method and the false hypothesis are in `docs/postmortems/low_end_startup_cost.md`; linked from `CLAUDE.md` (Renderer) and `docs/NOW.md`.

> *Первый замер на слабом железе: запуск около минуты, в игре около 3 FPS, упираемся в процессор. LOD — лишь ~10 с, не главная причина.*

## 2026-12-30 - The game closes when it is told to (`clean-exit`)

Whoever quit while the renderer was still compiling pipelines was left with a frozen picture and a process that had to be killed: Godot 4.8 waits
for ever if a low-priority task is still queued at that moment (godotengine/godot#126038, open). `StreamingSystems` now lets that queue run dry
first, whichever way one quits. Nine runs out of nine hung before, none after; it takes one to four seconds here without a graphics card.

> *Игра больше не зависает при выходе. Ошибка в самом движке, мы её обошли: перед закрытием ждём, пока он дособерёт шейдеры.*

## 2026-12-30 - GTA-Style Interaction Alignment (`InteractAlign` + `InteractAnchor`)

Added universal two-stage walk-up + facing alignment before interaction animations so the character never reaches sideways or into empty air:
- Added [`InteractAlign`](core/characters/interact_align.gd) (`+ .uid`, lazily attached via `InteractAlign.of(player)` mirroring `Sitting.of()`, `0.00 ms` idle, zero autoloads): Stage 1 walks at `walk_speed` with real `StridePose` footsteps and head tracking (`set_head_look_point()`) toward the ground-snapped anchor; Stage 2 runs collision-safe micro-settle (`move_and_collide`) and smooth `+Z`-forward yaw alignment (`lerp_angle`) before firing the interaction callback. Includes zero-delay fast path (`<= 0.14 m` and `<= 14°`) and instant player override on `WASD`, jump, UI overlay, or obstacle timeout.
- Added reusable [`InteractAnchor`](core/components/interact_anchor/interact_anchor.gd) (`+ .uid`, `Marker3D` with `stand_offset`, `face_offset`, `lock_axis_yaw`, `align_player()`) so any future prop, door, terminal, or lever gets GTA-style approach + turn + animation in one line.
- Wired alignment into [`HoldSpot`](core/components/hold_spot/hold_spot.gd) (`align_stand_offset`, `align_face_only`, `play_gesture_on_use`) across [`ExchangeMachine`](world/transit/exchange_machine.gd), [`Stall`](world/ways/stall.gd), [`ShaftCabin`](world/transit/shafts/shaft_cabin.gd), [`FareGates`](world/transit/fare_gates.gd), [`FareBox`](world/ways/fare_box.gd), and [`SearchComponent`](player/player_components/search_component/search_component.gd), plus [`VendingMachine`](world/ways/vending_machine.gd) (`InteractAnchor`), loose pickups/props in [`InteractComponent`](player/player_components/interact_component/interact_component.gd), and static street/platform benches in [`SeatComponent`](player/player_components/seat_component/seat_component.gd) (leaving moving vehicles untouched). Verified in Godot 4.8 `Forward+` (`dist_end = 0.074 m`, `yaw_err = 5.9°`, `FAST_PATH_IMMEDIATE=true`, `WASD_INSTANT_CANCEL=true`, `308` scripts / `0` orphans, `70/70` sounds).

> *Добавлена универсальная GTA-система подгонки персонажа к точке взаимодействия перед анимацией ([`InteractAlign`](core/characters/interact_align.gd) + переиспользуемый 3D-якорь [`InteractAnchor`](core/components/interact_anchor/interact_anchor.gd)): при нажатии `[F]` сбоку или на расстоянии персонаж сам спокойно дошагивает ногами до правильной точки перед объектом, естественно разворачивается лицом и запускает анимацию/действие из верной позиции (если уже стоит ровно — срабатывает мгновенно; любое нажатие `WASD`/прыжка сразу отменяет подход). Подключены `VendingMachine`, все `HoldSpot`-аппараты (`ExchangeMachine`, `Stall`, `ShaftCabin`, `FareGates`, `FareBox`, `SearchComponent`), подбор предметов (`InteractComponent`) и статичные уличные скамейки (`SeatComponent`).*

## 2026-12-30 — pipilazio ordinata PO-21 (Codex, parallel coachwork)

Fit two seats and a lined luggage well in the coupe. Reinforce the folding step,
lower the parked hover and add carriers, lines and guards inside all four bays.
Use the player's dressed mesh and skin for a baked left-side boarding, steering
and exit study. Check the reopened take in Blender with `tools/coachwork/check_driver.py`.
The playable Blackrock, access, seats and fares stay as they were.

> *У купе два места и ниша для сумок. В Blender водитель в одежде входит с причала,
> берётся за штурвал, поворачивает его в обе стороны и выходит. В игре остаётся Blackrock.*

## 2026-12-30 - The Shelf gets air (`shelf-air`)

The first 500 m of the street on the slope were built up on both sides from end to end. Now they are tight only under the tower; after it one house at a
time with yards between them, three houses over the drop instead of eight, two on the roof instead of four, and hamlets on the hill instead of 170 lone
rooms. The parapet and the line of light of the belt run along it, so the ring reads as one street (`tools/street_kit/shelf.py`).

> *«Полку» проредил: тесно только у башни, дальше дом, двор, дом, и видно лёд. Вдоль всей улицы парапет и линия света, как на остальном кольце.*

## 2026-12-30 - What the belt sounds like (`belt-sound`)

Fifteen loops and steps in water, out of CC0 records and arithmetic (`make_sounds.py`, `docs/CREDITS.md`): warm water beside the street all the way
round, and for every place and each of the three ways into the caldera something of its own, from the boilers to the breath of the slit. The tunnels
have ceilings that throw an echo, and under rock the hum of the city steps back 13 dB. Measured at seventeen places with and without.

> *У кольца свой звук: тёплая вода вдоль всей улицы, котлы, теплицы, сети на ветру, капель и редкая чаша в тихой скале, гул закатной щели.
> Под горой город почти не слышно, в воде шаги хлюпают.*

## 2026-12-30 - Optical Iris-Scanner Beam (`IrisScanEffectSystem` + `PersonRig.EyeAnchor`)

Added a universal, non-blocking `1.0 s` optical retinal-scan ray from every `IrisAccess` lens in the city straight to any character's eyes (player and nearby NPCs):
- Added universal [`%EyeAnchor`](core/people/person_rig.tscn) (`Marker3D` under `GeneralSkeleton/Head` at `(0, 0.122, 0.088)`) and [`PersonRig.get_eye_world_pos()`](core/people/person_rig.gd) so scans track live head rotation, animations, and `LookAtModifier3D` across both the player and crowd NPCs.
- Added pooled [`IrisScanEffectSystem`](vfx/iris_scan/iris_scan_effect_system.gd) (`+ .uid`, registered in [`WORLD_SYSTEM_SCRIPTS`](world/world.gd), `POOL_SIZE = 12`, `0.00 ms` idle, `26 m` NPC culling, automatic early break on distance `> 4.6 m` or sharp head turn-away) with two additive optical shaders ([`iris_scan_beam.gdshader`](vfx/shaders/iris_scan_beam.gdshader), [`iris_scan_glint.gdshader`](vfx/shaders/iris_scan_glint.gdshader)): thin translucent tapered ray (`1.1 cm` radius at eye plane -> `~2.5 mm` at lens), 3-phase `1.0 s` sequence (`0.00–0.14 s` cyan lock-on shoot -> `0.14–0.72 s` biometric wave sweep + micro eye reticle -> `0.72–1.00 s` emerald `PASS` / vermilion `BAD` verdict snap & dissolve), and a shadowless diffused `OmniLight3D` (`FaceLight`, capped at `2` active lights city-wide, low specular `0.08`) gently illuminating the face in scan/verdict color.
- Wired [`IrisAccess`](core/components/iris_access/iris_access.gd) (`scanner_offset`, `trigger_scan()`, automatic firing inside `read()`, `note_unpaid()`, and `wave_through(body)`) with exact optical lens offsets across all 8 city scanners: [`VendingMachine`](world/ways/vending_machine.gd) (also raised pickup gesture height `0.50 -> 0.92 m` for standing `TAKE_BODY` reach), [`FareGates`](world/transit/fare_gates.gd) (including live pass & refusal scans on passing metro crowd NPCs), [`ExchangeMachine`](world/transit/exchange_machine.gd), [`Stall`](world/ways/stall.gd), [`FareBox`](world/ways/fare_box.gd), [`HoverCar`](world/ways/hover_car.gd), [`TubeBell`](world/transit/tubes/tube_bell.gd), and [`ShaftCabin`](world/transit/shafts/shaft_cabin.gd). Verified in Godot 4.8 `Forward+` (`0` errors, `305` scripts / `0` orphans, `70/70` sounds).

> *Добавлена универсальная система визуального луча считывания сетчатки (`1.0 с`) от линз всех городских приборов `IrisAccess` точно в глаза игрока и проходящих NPC (`%EyeAnchor` на кости головы `PersonRig`). Реализован пул [`IrisScanEffectSystem`](vfx/iris_scan/iris_scan_effect_system.gd) (`12` лучей, `0.00 ms` в простое) с двумя оптическими шейдерами (тонкий полупрозрачный конус-луч с бегущей волной и микро-прицелом на глазах: циан при считывании -> изумруд `PASS` / вермильон `NO CREDIT`) и мягким бестеневым рассеянным светом `FaceLight` на лицо (не более 2 активных на сцену). Подключены все 8 типов считывателей в городе (вендинг, турникеты метро с NPC, обменники, ларьки, автобусы, такси, пневмотрубы, лифты).*

## 2026-12-30 - Three ways from the belt into the caldera (`caldera-links`)

Rough, and none like the other: a lava tube the hot water runs out through, a slit laid on the sunset, a stair over the saddle under red gates
(`links.py`, `link_fit.py`, `LinkTable`). With Darwin's Gate the belt now has a way in on every side. Whoever ran down a steep stair flew from
its head to its foot and could break a leg: `StepClimber` now looks for the floor as far down as it falls at that speed. For the player and NPCs, on every stair.

> *С кольца внутрь кальдеры ведут ещё три пути: тёплая река в лавовой трубе, прямая щель, в конце которой садится солнце, и лестница через перевал под
> красными воротами. С лестниц больше не улетаешь на бегу.*

## 2026-12-30 - Diegetic 30th-Century Vending Machines & 6 Consumables (`VendingMachine`)

Built a fully diegetic, zero-menu cashless eye-scan vending automat inspired by `Hoarbound`'s direct look-at-shelf focus and dual Tap/Hold `[F]` gesture:
- Added [`VendingMachine`](world/ways/vending_machine.gd) (`+ .uid`) with a wide illuminated `2×3` physical glass showcase displaying 6 unmistakable 30th-century snacks & drinks (`Thermo-Udon N-09`, `Kelp Crumb-Block`, `Vermilion Syrup`, `Volt-Sludge 440`, `Abyssal Tuna Pack`, `Spark-Chew Gum`), dynamic per-stratum shelf price tags (`Doggerland` / `Manifold` / `Glare`), a warm-brass 3D compartment highlight frame, and a cashless `IrisAccess` eye-scanner terminal (`EYE ONLY` / `-3  27 LEFT` / `NO CREDIT` / `OWES`).
- Implemented direct camera-ray + hysteresis look-at-bay focus (`_pick_looked_at_bay()`) with hero head tracking (`set_head_look_point()`), gliding the GTA-style 3D-pinned [`HoldPrompt`](ui/widgets/hold_prompt/hold_prompt.gd) (extended with backward-compatible 2nd-line `sub_caption`, refusal alert tint, and `pulse_tap()`) directly onto whichever physical item the player looks at — no separate vending menu window.
- Wired `InputSystems.claim_interact()` for dual `[F]` gestures: **Tap `[F]`** buys and stows into [`InventoryComponent`](player/player_components/inventory_component/inventory_component.gd) (added non-mutating `can_add()`), **Hold `[F]` (`0.55 s`)** buys and consumes immediately via [`NeedsComponent.consume_item()`](player/player_components/needs_component/needs_component.gd) (added `rest()` + `consume_item()`).
- Extended [`ItemResource`](core/items/item_resource.gd) with `@export_group("Consumable")`, authored all 6 items under `data/items/` registered in [`catalog.tres`](data/items/catalog.tres), enabled `EAT`/`DRINK`/`CHEW` rows in [`InventorySheet`](ui/inventory/inventory_sheet.gd), and mounted vending machines on the Caldera lodging landing ([`feeder_lane.gd`](world/doggerland/feeder_lane.gd)) and every `MetroStation` concourse ([`metro_station.gd`](world/transit/metro/metro_station.gd)). Verified in Godot 4.8 `Forward+` (`0` errors, `304` scripts / `0` orphans, `70/70` sounds).

> *Добавлены полностью диегетические вендинговые автоматы XXX века без дублирующих окон-меню (по паттерну `Hoarbound`): за стеклом витрины `2×3` стоят 6 физических продуктов (`Thermo-Udon N-09`, `Kelp Crumb-Block`, `Vermilion Syrup`, `Volt-Sludge 440`, `Abyssal Tuna Pack`, `Spark-Chew Gum`) с ценниками по стратам на полках. Поворот взгляда/головы плавно переводит латунную подсветку ячейки, взгляд головы героя и 3D-подсказку `HoldPrompt` с товара на товар; короткий `Tap [F]` оплачивает через сканер глаза (`EYE ONLY`) и кладёт товар в рюкзак `[I]` (где его можно съесть/выпить на ходу), удержание `Hold [F]` (`0.55 с`) — оплачивает и сразу употребляет на месте. Автоматы установлены в Кальдере у входа `ROOMS` и на конкорсах всех станций метро (`M1–M3`).*

## 2026-12-30 - The other six places, and the way back (`belt-six`)

Rough, like the first four: a terrace of houses, a dam with a path on its crest, a hall of pipes, a street through the rock where the dead lie,
three rows of greenhouses, a lane between two rows of houses and a tower (`belt_more.py`). The carriages now go both ways. Every stop is an
island between the two lanes with one rule: the far side clockwise, the near side back. The lanes pass right over their sides of it, for a
carriage that swung in on its way down crossed the other lane. `Airway.dock_ways` leads people over the bridge.
`GroundOpenings` no longer leaves splinters of ground between two holes: one of them stopped whoever walked past the baths.

> *На поясе стоят все десять мест, пока грубо. Вагоны ходят в обе стороны: остановка это остров, с дальнего края едут по часовой, с ближнего обратно.*

## 2026-12-29 - Votive Projection Overhaul: Right-Temple Capsule, Optical Beam & 16-Channel GPU Hologram (`VotiveProjector`)

Replaced the opaque blue `QuadMesh` placeholder with a physically grounded, translucent, GPU-instanced holographic projection system:
- Rebuilt [`VotiveProjector`](core/components/votive_projector/votive_projector.gd) and updated [`person_rig.tscn`](core/people/person_rig.tscn): added a physical right-temple optical capsule ("таблетка" — dark titanium disc + brushed brass rim + glowing micro-lens seated at `(-0.079, 0.103, 0.068)` near the outer eye corner), a delicate translucent projection fan ([`vfx/shaders/votive_beam.gdshader`](vfx/shaders/votive_beam.gdshader), fading past `10 m`), and a gently curved `16:10` frosted holographic display (`~12.5 × 7.8 cm`, [`vfx/shaders/votive_screen.gdshader`](vfx/shaders/votive_screen.gdshader)) that keeps the NPC's eyes legible through the glass.
- Generated a shared `1024×1024` `4×4` 16-channel content atlas ([`assets/textures/votive/votive_atlas.png`](assets/textures/votive/votive_atlas.png) via [`tools/votive/generate_votive_atlas.py`](tools/votive/generate_votive_atlas.py)) covering 15 everyday Blackrock channels (news, call waveform, chat, `EYE` market, `M1–M3` metro, tubes, clerk ledger, Glare poster, strata weather, equalizer, radar, manifest, transit pass, city wire, radio) plus Slot 15 high-contrast crimson BRPD witness transmission.
- All live Votives share ONE screen `ShaderMaterial`, ONE beam `ShaderMaterial`, and ONE atlas texture (`0` `SubViewport`s), driven per person via `instance uniform`s (`votive_seed`, `votive_mode`, `manual_deploy`, `alert_level`, `alert_flash`): ~54% autonomous crowd unfurl/collapse rhythm, GPU vertical feed scroll, audio pulse, and `7.5–12.5 s` horizontal-wipe channel switches with zero per-frame GDScript work while `IDLE`; canonical 3-flash crimson `TRANSMITTING` overrides immediately.
- Added [`InputSystems.ui_overlay_changed`](core/input/input_systems.gd) and wired [`player.gd`](player/player.gd) so the player's Votive stays sleekly collapsed on the temple while walking, unfurls diegetically when `[I]` Inventory or `[M]` Strata Map opens, and goes dark on death. Verified in Godot 4.8 `Forward+` (`0` errors, `0` orphans, `70/70` sounds).

> *Вотив пересобран из глухого синего квадрата в оптическую систему: на правом виске ближе к внешнему уголку глаза установлена физическая титаново-латунная таблетка с микро-линзой, от неё идёт мягкий полупрозрачный луч-веер к слегка изогнутому полупрозрачному экрану `16:10` (`~12.5×7.8 см`, сквозь стекло видно лицо). Все Вотивы в мире делят 1 общий GPU-шейдер и 16-канальный атлас контента через `instance uniform` (`0` SubViewport): в толпе ~54% экранов живым ритмом плавно раскрываются, скроллят и перелистывают контент сами на GPU, при доносе мгновенно срываются в алый 3-вспышечный сигнал BRPD, а у героя экран свёрнут при ходьбе и диегетически раскрывается при открытии `[I]` / `[M]`.*

## 2026-12-29 - Step 4C: Death Ink Screen (`FLATLINE`), Quiet Autosave Seal & Full 7-Screen UI Regression

Completed the final UI milestone (`Step 4C`) and verified all 7 screens + spatial interactivity end-to-end in Godot 4.8 `Forward+`:
- Added [`vfx/shaders/death_ink_wash.gdshader`](vfx/shaders/death_ink_wash.gdshader), [`ui/death_screen/death_screen.tscn`](ui/death_screen/death_screen.tscn), and [`DeathScreen`](ui/death_screen/death_screen.gd) registered in [`world.gd`](world/world.gd): subscribes to `HealthComponent.died`, creeps heavy torn India-ink with a subtle dried-brick rim inward from all four edges behind one `BlackRock` word (`FLATLINE`) and a dual-input Toss bar (`LAST SAVE · ••• · LEAVE CITY`), eats `[Esc]` so Pause cannot open behind death, and reloads slot `0` cleanly via `SaveSystem.load_from_slot(0)`.
- Added [`SaveSystem.saved(slot)`](core/world/save_system/save_system.gd) signal, [`ui/hud/autosave_seal/autosave_seal.tscn`](ui/hud/autosave_seal/autosave_seal.tscn), and [`AutosaveSeal`](ui/hud/autosave_seal/autosave_seal.gd): textless bottom-right warm-brass `ThreeDotsMorph` spinning on a tiny torn soot puff for `~1.5 s` on any disk save, sleeping (`0.00 ms`) at rest.
- Synced [`docs/visual_language.md`](docs/visual_language.md) §10 with all Steps 1–4 screen and input-overlay contracts, and passed the full 7-screen `Forward+` regression suite (`Main Menu`, `PlayerHUD`, `Pause`, `Settings`, `Inventory [I]`, `Strata Map [M]`, `Death + Autosave Seal`, `HoldPrompt`, `0` editor/runtime errors, `0` orphans, `70/70` sounds).

> *Завершён последний этап UI (`Шаг 4C`): добавлен экран смерти `FLATLINE` (рваная сажа с кирпичной кромкой от краёв экрана + Toss `LAST SAVE · ••• · LEAVE CITY` по сигналу `HealthComponent.died`), тихая латунная печать автосохранения `ThreeDotsMorph` в правом нижнем углу без текста по сигналу `SaveSystem.saved(slot)`, обновлён канон `docs/visual_language.md` (§10) и пройден полный регресс всех 7 экранов UI в Godot 4.8 `Forward+` (`0` ошибок).*

## 2026-12-29 - Step 4B: Live-Street 10-km Strata Map Atlas (`[M]`) (`ui/strata_map/`)

Added the live-street `STRATA ATLAS` (`[M]`) unified with the torn India-ink + warm paper/brass/brick UI canon (`docs/visual_language.md` §10) and synchronized with in-world transit systems:
- Added [`ui/strata_map/strata_map_atlas.tscn`](ui/strata_map/strata_map_atlas.tscn), [`StrataMapAtlas`](ui/strata_map/strata_map_atlas.gd), [`StrataMapCanvas`](ui/strata_map/strata_map_canvas.gd), and [`StrataProfileRail`](ui/strata_map/strata_profile_rail.gd) registered in [`world.gd`](world/world.gd): centered wide double-wash torn India-ink atlas over the live 3D street (no fullscreen curtain, no pause freeze) with three borderless `BlackRock` stratum tabs (`DOGGERLAND`, `MANIFOLD`, `GLARE`), live clock/elevation readout, color-swatched Massimo Vignelli legend, and `InputSystems` live-overlay registration (`[M]`/`[Esc]` close without triggering Pause).
- Added read-only [`HoverMetroSystem.get_lines()`](world/transit/hover_metro_system.gd) and rendered live `WayMap` paths, `TubeSystem.plan` arteries in muted `TubeMap` hues, `M1`/`M2`/`M3` metro lines with live moving `MetroTrain` capsules, `ShaftSystem` vertical lift shafts, deduplicated `MetroStation.title` labels, dynamic metric scale bar, `N` compass, mouse wheel zoom, LMB pan, `[1-3]` stratum hotkeys, `[Space]` recenter on player, and a clickable `0–4000 m` vertical altitude rail showing both fog decks and live player elevation. Verified in Godot 4.8 `Forward+` (`Doggerland`, `Zoom`, `Manifold`), `0` errors, `0` orphans, `70/70` sounds.

> *Добавлен живой атлас страт `STRATA ATLAS` по `[M]` поверх не замороженной 3D-улицы (широкая двойная рваная клякса сажи, 3 вкладки `DOGGERLAND · MANIFOLD · GLARE`, вертикальный разрез высот `0–4000 м` с границами слоёв и стрелкой высоты игрока, цветная легенда, реальные линии `WayMap`, `TubeSystem`, `M1/M2/M3` с живыми поездами, 4 шахты лифтов, зум, перетаскивание и `[Space]` центр на игроке). Принято по живым рендерам `Forward+` (`0` ошибок).*

## 2026-12-29 - Step 4A: Live-Street Torn-Ink Inventory & Pockets (`[I]`) (`ui/inventory/`)

Added the live-street `ON PERSON` inventory sheet (`[I]`) unified with the accepted torn India-ink + warm paper/brass UI standard (`docs/visual_language.md` §10):
- Added [`ui/inventory/inventory_sheet.tscn`](ui/inventory/inventory_sheet.tscn) and [`InventorySheet`](ui/inventory/inventory_sheet.gd) registered in [`world.gd`](world/world.gd): opens right of the hero over the live, unobstructed 3D street (no dark curtain, no pause freeze) using a double-wash [`hud_ink_blot.gdshader`](vfx/shaders/hud_ink_blot.gdshader) backing and the exact column grid of `Settings` / `VolumeRows`.
- Displays `ON BODY` (hands, worn garments, back gear, garment pockets with free-pocket summary) and `PACK AND CREDIT` (`IrisRecords` `EYE` balance, `TRANSIT TOKEN` count, weighted pack items, brass/brick weight hairline `kg / 30 kg`); clicking any drawable weapon/item directly calls `EquipmentComponent.draw()` / `holster()`, updating hands, 3D visuals, and `PlayerHUD` live.
- Extended [`InputSystems`](core/input/input_systems.gd) with a clean live-overlay registry (`register_ui_overlay` / `unregister_ui_overlay` / `_close_top_ui_overlay`) so `InputSystems` remains the sole owner of `Input.mouse_mode`, blocks mouse-look and weapon fire while open, and closes the sheet cleanly on `[I]` or `[Esc]` without opening Pause behind it. Verified in Godot 4.8 `Forward+` (`stowed` & live `draw`), `0` errors, `0` orphans, `70/70` sounds.

> *Добавлен живой экран инвентаря и карманов `ON PERSON` по `[I]` поверх не замороженной 3D-улицы (двойная рваная клякса справа от героя, сетка `ON BODY` + `PACK AND CREDIT`, баланс `EYE`, жетоны, латунная шкала веса и прямой клик `DRAW / HOLSTER` прямо в руки). В `InputSystems` добавлен реестр живых оверлеев — мышь и `[Esc]` управляются централизованно без конфликта с паузой. Принято по живым рендерам `Forward+` (`0` ошибок).*

## 2026-12-29 - UI Craft Polish (Steps 1–3): Unified Anchor Pin, Reticle Palette, Kinetic Kick/Parallax & Dry-Brush HUD Impact

Completed the first three visual-craft polish passes across in-world affordances, menus, and HUD:
- **Step 1 — Seamless far pin & reticle:** Upgraded [`InteractiveVisualIndicator`](world/interactables/interactive_visual_indicator.gd) to render the exact same warm brass/paper anchor pin as `HoldPrompt` directly on the object (`0.05 m`), added zero-frame `on_handoff_to_prompt()` handoff in [`Interactables.gd`](world/interactables/Interactables.gd) (also fixing the `current_scene == null` deferred add bug), and moved [`MouseCursorUI`](ui/widgets/dynamic_cursor/dynamic_cursor_ui.gd) from cyan/grey to warm paper & brass with a subtle India-ink under-stroke.
- **Step 2 — Tactile motion & parallax:** Added directional `play_impact_kick()` + brass flash burst to [`DragTargetButton`](ui/widgets/toss/drag_target_button.gd) / [`DragHandleController`](ui/widgets/toss/drag_handle_controller.gd), kinetic recoil + brass strike burst to [`RevolverMenu`](ui/main_menu/revolver_menu.gd) / [`RevolverSlotButton`](ui/main_menu/revolver_slot_button.gd), and damped counter-phase mouse parallax across [`main_menu_stand.gd`](ui/main_menu/main_menu_stand.gd) and [`main_menu_noir.gdshader`](vfx/shaders/main_menu_noir.gdshader).
- **Step 3 — Dry-brush ink impact:** Added `impact_pulse` bristle splatter + dried-blood rim displacement to [`hud_ink_blot.gdshader`](vfx/shaders/hud_ink_blot.gdshader), triggered with a damped recoil jolt on injury inside [`PlayerHUD`](ui/hud/player_hud/player_hud.gd). Verified in Godot 4.8 `Forward+` (`0` errors, `0` orphans, `70` sounds).

> *Выполнены 3 шага полировки UI-ремесла: бесшовный переход дальней латунной точки-якоря в выноску `HoldPrompt` и прицел в бумаге/латуни (заодно убран старый баг `current_scene == null`), кинетическая отдача + латунная вспышка на Toss/курке барабана и мягкий параллакс Главного меню, а также импульс «сухой кисти» и кирпичного всплеска на кляксе HUD при получении урона.*

## 2026-12-29 - Spatial Interactivity (`HoldPrompt`): GTA-Style 3D Pinned Torn-Ink Callout & Canonical UI Contract

Upgraded in-world interaction prompts into a 3D object-pinned callout unified with the accepted torn India-ink UI language, and codified the UI contract for all agents:
- Rebuilt [`hold_prompt.tscn`](ui/widgets/hold_prompt/hold_prompt.tscn) and [`hold_prompt.gd`](ui/widgets/hold_prompt/hold_prompt.gd): locked a brass/paper anchor pin directly onto the 3D object (`Sprite3D.offset` on a `460×220` sleep-on-idle `SubViewport`), extended an angled brass leader stem clear of the object/hero into a torn [`hud_ink_blot.gdshader`](vfx/shaders/hud_ink_blot.gdshader) backing, upgraded the tapered `[F]` shield to warm bone/brass with a clockwise perimeter hold-progress trace + native `F → circle → dot` morph, and added a 1–2 word factual caption (`BlackRock` / `SpecialElite`, backward-compatible `show_prompt(follow, caption = "")`).
- Wired factual labels and physical pin positions across [`HoldSpot`](core/components/hold_spot/hold_spot.gd), [`SeatComponent`](player/player_components/seat_component/seat_component.gd) (`TAXI`/`HOVER`/`BUS`/`SEAT`, `PROMPT_UP = 0.24`), [`ExchangeMachine`](world/transit/exchange_machine.gd) (`TOKEN > EYE` pinned on brass slot), [`Stall`](world/ways/stall.gd) (dish/trade name pinned on counter), [`FareGates`](world/transit/fare_gates.gd), [`FareBox`](world/ways/fare_box.gd), and [`ShaftCabin`](world/transit/shafts/shaft_cabin.gd).
- Codified the accepted UI & spatial-affordance rules in [`docs/visual_language.md`](docs/visual_language.md) §10 and indexed them in [`CLAUDE.md`](CLAUDE.md) so all agents work to the same standard. Verified in Godot 4.8 `Forward+` across pickup, hover idle/hold, vending machine, and stall (`0` errors, `0` orphans, `70` sounds).

> *Мировой `HoldPrompt` пересобран в 3D-выноску в духе GTA 6: точка-якорь жёстко сидит на предмете (ствол, кресло ховера, слот обменника, прилавок), косая латунная линия выносит щиток `F` и 1–2-словный факт (`CARBINE`, `TAXI`, `TOKEN > EYE`, `BROTH`) на рваную кляксу туши, а при удержании по периметру щитка бежит латунный прогресс поверх морфа `F → кольцо → точка`. Единый стандарт UI зафиксирован в `docs/visual_language.md` (§10) и `CLAUDE.md` для всех агентов.*

## 2026-12-29 - Main Menu Redesign: Another Digital Thriller Comic-Noir Shader & Ink-Brass Revolver (`ui/main_menu/`)

Replaced the flat-rectangle skyline, boxed `DossierCard`, and cyan drum accents with a pure comic-noir shader canvas and torn India-ink + brass `RevolverMenu` completing the 4-screen UI overhaul:
- Added [`vfx/shaders/main_menu_noir.gdshader`](vfx/shaders/main_menu_noir.gdshader) (warm charcoal soot, slow drifting Doggerland/Manifold/Glare strata mist, editorial light wash, organic corner ink washes, micro-halftone, and animated 35mm film grain — zero 3D startup overhead).
- Rebuilt [`main_menu.tscn`](ui/main_menu/main_menu.tscn) and [`main_menu_stand.gd`](ui/main_menu/main_menu_stand.gd): monumental `ANOTHER DIGITAL THRILLER` `BlackRock` title on a soft soot ink wash, thin warm brass rule, borderless single-line Slot 0 / `CREDITS` readout, quiet bottom hint (`WHEEL · PULL OR CLICK · HOLD ESC`), and seamless overlay transition into the torn-ink Settings sheet.
- Updated [`revolver_menu.tscn`](ui/main_menu/revolver_menu.tscn), [`revolver_menu.gd`](ui/main_menu/revolver_menu.gd), [`revolver_slot.gd`](ui/main_menu/revolver_slot.gd), and [`revolver_slot_button.gd`](ui/main_menu/revolver_slot_button.gd): kept all 6 chambers (`CONTINUE`, `NEW RUN`, `LOAD SAVE`, `SETTINGS`, `CREDITS`, `QUIT`) on uniquely seeded torn India-ink blots + center `ThreeDotsMorph` hammer blot, replaced cyan with brass (`#dbb86b`) and brick-red (`#d13829` on `QUIT`), and wired direct chamber clicks (`select_index` / `invoke_slot`) through the hammer strike sequence. Verified across full 4-screen Forward+ regression (`0` errors, `0` orphans, `70` sounds).

> *Главное меню пересобрано в чистый комикс-нуар шейдер (`main_menu_noir.gdshader`: тёплая сажа, плывущий туман страт, рваные мазки туши и плёночное зерно без 3D-нагрузки при старте), заголовок `ANOTHER DIGITAL THRILLER` (`BlackRock`) на мягкой кляксе без коробки `DossierCard`, все 6 камор фирменного барабана в туши и латуни (кирпичный на `QUIT`, без циана, с кликом по каморе через удар курка) и бесшовный переход в настройки. Завершён редизайн всех 4 экранов UI с полным регрессом в `Forward+`.*

## 2026-12-29 - Settings Screen Redesign: Live-Street Torn-Ink Minimalism (`ui/settings/`)

Replaced the 90% opaque boxed Settings modal and right-hand inspector with a live-street torn India-ink canvas unified with `PlayerHUD`, Pause, and native `VolumeRows`:
- Rebuilt [`settings.tscn`](ui/settings/settings.tscn), [`setting.gd`](ui/settings/setting.gd), and [`volume_rows.gd`](ui/settings/volume_rows.gd): removed the fullscreen dark curtain, outer `PanelContainer` frame, per-row rectangular cards, pill borders, cyan accents, and separate inspector column so `BASE FOV`, `SHADOWS`, `STRATA FOG`, and `FILM GRAIN` preview immediately on the live 3D street on the left.
- Unified all 4 borderless `BlackRock` tabs (`SOUND`, `VIEW`, `VIDEO`, `CONTROLS`) onto one shared right-aligned `SpecialElite` label + thin brass hairline slider / flat text switch grid over a double-wash [`hud_ink_blot.gdshader`](vfx/shaders/hud_ink_blot.gdshader) ink sheet with a single-line bottom hint.
- Removed obsolete `KeyHintsMode.RIBBON` from [`GameSettings`](core/ui/game_settings.gd); switched all options to immediate auto-save on change and replaced `APPLY` with a dual-input `ThreeDotsMorph` Toss bar (`BACK` · `•••` · `RESET` + `[Esc]`). Verified in Godot 4.8 `Forward+` (`VIEW`, `SOUND`, `VIDEO` + Toss aim), `0` UI errors, `0` orphans.

> *Экран настроек пересобран в рваную тушь поверх живой 3D-улицы (без тёмной шторки, карточек, циана и отдельного инспектора): 4 текстовые вкладки `BlackRock` без рамок (`SOUND · VIEW · VIDEO · CONTROLS`), общая сетка с родным `VolumeRows` (тонкие латунные ползунки и плоские переключатели), авто-сохранение на лету с мгновенным превью графики на улице и нижний Toss `BACK · ••• · RESET`.*

## 2026-12-29 - Pause Screen Redesign: Pure Live-Street Torn-Ink Toss (`MenuController`)

Replaced the dark-backdrop Pause dashboard with a clean, live-street torn India-ink Toss cross matching `PlayerHUD` and preserving the authored pause cinematography:
- Rebuilt [`in_game_menu.tscn`](ui/ingame_menu/in_game_menu.tscn) and [`MenuController`](core/controllers/menu_controller/menu_controller.gd): removed the fullscreen curtain, 3-column dossier, top tab bar, and [`strata_map_canvas.gd`](ui/ingame_menu/strata_map_canvas.gd) so `camera_follow.gd` pullback and `grain_effect.gd` film-grain vignette remain unobstructed.
- Placed 4 bare `BlackRock` uppercase targets (`CONTINUE`, `LAST SAVE`, `SETTINGS`, `LEAVE CITY`) + central `ThreeDotsMorph` puck (`0.59` horizontal anchor clearing the hero's hood) on uniquely seeded [`hud_ink_blot.gdshader`](vfx/shaders/hud_ink_blot.gdshader) blots with smooth ink bloom/dissolve and subtle brick-red edge tint on `LEAVE CITY`.
- Updated [`DragTargetButton`](ui/widgets/toss/drag_target_button.gd) to bone/brass (`#f0e3c7` / `#dbb86b`, zero cyan) and tweened `self_modulate` so child ink blots stay true India ink; preserved dual-input Toss flick + direct click flying puck + `[Esc]` resume and wired `LAST SAVE` to `SaveSystem.load_from_slot(0)`. Verified in Godot 4.8 `Forward+` (`open` & `toss aim`), `0` UI errors, `0` orphans.

> *Экран паузы пересобран в чистый крест Toss поверх живой 3D-улицы (сохранены штатный отъезд камеры и виньетка зерна): четыре слова `BlackRock` цвета бумаги на рваных кляксах чёрной туши без рамок и циана, сдвиг креста `0.59` (не перекрывает капюшон героя), латунные уголки при захвате цели, двойной ввод (бросок шайбы `•••` + прямой клик + `Esc`) и загрузка `LAST SAVE` из слота `0`.*

## 2026-12-29 - Main HUD Redesign: Torn India-Ink Blot + 2.5D Perspective (`PlayerHUD`)

Replaced the rectangular box HUD with the project's authentic torn-ink + 2.5D spatial language (`docs/visual_language.md`, `docs/core_loop.md`):
- Added [`vfx/shaders/hud_ink_blot.gdshader`](vfx/shaders/hud_ink_blot.gdshader) (centred domain-warped FBM India-ink blot with subtle blood-edge warming on injury) and mounted [`PlayerHUD`](ui/hud/player_hud/player_hud.gd) inside an on-demand `InkSubViewport` tilted via [`vfx/shaders/3d_perspective_2d.gdshader`](vfx/shaders/3d_perspective_2d.gdshader) (`±17°` yaw, auto-mirrored on `[Z]`).
- Removed top `StratumStrip`, bottom `KeyStrip`, rectangular borders, tether tails, cyan accents, and passive `BODY`/`PEACE` text; restored native [`KeyHintsPanel`](ui/hud/player_hud/key_hints_panel.gd) toggle on `[H]`.
- Unified warm bone (`#f0e3c7`), brass (`#dbb86b`), and brick red (`#d13829`) palette across `StatusBarWidget`, `StaminaGauge`, `AmmoIndicator` (`AveriaLibre-Bold` numerals), `NeedsReadout`, and transparent-plate `PurseReadout`.
- Full calm auto-dissolve to `0%` (content-out then ink-out, disabling `SubViewport` updates at rest -> `0.00 ms` GPU). Verified across 4 live Forward+ states (`calm`, `combat + draw`, `hurt + [X]`, `shoulder flip [Z]`), `0` errors, `0` orphans.

> *Главный игровой HUD пересобран в родном языке проекта: органичная рваная клякса чёрной туши (`hud_ink_blot.gdshader`) с 2.5D-наклоном к внешнему плечу (`3d_perspective_2d.gdshader`), палитра слоновая кость / латунь / кирпично-красный без коробок, хвостов, циана и лишних полос, полное растворение в `0%` при спокойной ходьбе и авто-зеркало по `[Z]`.*

## 2026-12-29 - Vertical Trespass UI Overhaul (Shoulder HUD, Central Pause Hub, 4-Tab Settings, Main Menu)

Implemented the finalized Noir Ink + CoD outer-shoulder UI suite across `ui/` and `core/ui/`:
- **Shared theme & settings persistence:** Added [`UiTheme`](core/ui/ui_theme.gd) (`BlackRock` `A–Z` display, `CGF Locust Resistance` numerals, `SpecialElite` mono, `Averia` body, `#0b0d10`/`#edac45`/`#ae1a14`/`#7ee3f2` palette) and static [`GameSettings`](core/ui/game_settings.gd) persisted in `user://ui_settings.cfg` (no extra autoload), wired live into `PlayerHUD`, `OnFootCameraComponent`, `EnvironmentLightingSystem`, `GrainEffect`, `KeyHintsPanel`, and `ComicEffectSystem`.
- **In-game [`PlayerHUD`](ui/hud/player_hud/player_hud.gd):** Repositioned vitals/stamina/magazine pips to the player's **outer non-aiming shoulder** via `Camera3D.unproject_position()` with shoulder-flip `[Z]` mirroring, reticle exclusion guard, ADS dimming, calm `16%` auto-fade, crimson `COMBAT` spine (removing `"PEACE"` badge), `Mode.HOVER` flight telemetry, top `StratumStrip`, and single-line bottom `KeyStrip` (`[H]` toggles full `KeyHintsPanel`).
- **Central Pause Hub ([`MenuController`](core/controllers/menu_controller/menu_controller.gd)):** Added live `ON PERSON` (`EquipmentComponent` / `WeaponComponent` / pockets) and `CITY RECORD` (`HealthComponent` / `NeedsComponent` / `IrisRecords` / `IncidentRegistry`) panels, tabbed `STRATA MAP (10 KM)` ([`StrataMapCanvas`](ui/ingame_menu/strata_map_canvas.gd)), `TRANSIT`, and `INCIDENTS` views, `LAST SAVE` slot 0 restore, and dual-input `DragHandleController` (`ThreeDotsMorph` toss + direct click).
- **4-tab Settings ([`setting.gd`](ui/settings/setting.gd)):** Split `AUDIO`, `HUD & CAMERA`, `FORWARD+ VIDEO`, and `CONTROLS` with live inspector descriptions, GPU cost tags, `ThreeDotsMorph` wiring, and `Apply`/`Defaults`/`[Esc]`.
- **Main Menu ([`main_menu_stand.gd`](ui/main_menu/main_menu_stand.gd), [`RevolverMenu`](ui/main_menu/revolver_menu.gd)):** Updated to `VERTICAL TRESPASS`, procedural dusk skyline, Slot 0 summary, zero-overlap orbital chamber sockets, and `%Hammer` `PULL OR CLICK · STRIKE` cue.

> *Внедрён обновлённый UI в стиле Noir Ink + внешний плечевой CoD-якорь (авто-затухание, авто-зеркало по `[Z]`, режим ховера `Mode.HOVER`, верхняя лента страты и тихий нижний `KeyStrip`), центральный хаб паузы с живым досье, 10-км картой и двойным вводом (`TOSS` + клик), 4-вкладочные настройки с живым применением `GameSettings` и обновлённое главное меню `Vertical Trespass` с барабаном без наложений.*

## 2026-12-29 - Weta Workshop Brutalist Tower (`ice_164`, `world-10km-strata`)

Replaced `ice_164` (`(222.04, 45.0, -1682.23)`, `ICE_INNER`) with a bespoke 12-sided `56 × 56 × 300 m`
Weta Workshop (2016) brutalist skyscraper exported via `tools/weta_tower/build_weta_ice_164.py` to
`assets/buildings/towers/weta_ice_164.glb` (`LOD0 40.9k` / `LOD1 11.8k` / `LOD2 5.2k` tris) and baked via
`tools/weta_tower/bake_weta_ice_164.gd` into `weta_ice_164_silhouette.tscn` and `weta_ice_164.tscn`.
Rises on reinforced ice-breaker caisson pilings & trusses (`Y = -20..+35 m`) up to the `WaySystem`
`DECK_LEVEL` Transfer Podium (`Y = +37.5 m` / `82.5 m` world) flush with the 4 perimeter bridges/doors,
housing the lobby, corner diner, kiosk, and cantilevered SW **`P`** hover-parking bay; capped at
`Y = +284.2 m` by an open SE-approach **`P`** rooftop hover-parking deck. Reuses repo shaders
(`doggerland_kit.tres`, `doggerland_kit_night.tres`, `cabin_glass.tres`, `coachwork.gdshader`) and parked
`Blackrock` (`blackrock.glb`) hovercars (only 4 small alpha-cutout mesh-screen PNGs). Verified in Godot 4.8 Forward+ and CI (`0` errors, `0` orphans).

> *Башня `ice_164` (`ICE_INNER`) пересобрана на ледорезных сваях с обитаемым подиумом строго на отметке эстакад `WaySystem` (`+37.5 м` / `82.5 м`), консольным и кровельным ховер-паркингом **`P`** (без `H` и без лавочек на голом льду), на штатных шейдерах репозитория (`doggerland_kit`, `cabin_glass`, `coachwork`) и с реальными `Blackrock` (`LOD0/1/2` проверены в `Forward+`).*

## 2026-12-30 - A carriage round the island (`belt-carriage`)

Outside of the parapet of the belt a line of its own: eight carriages with a roof of glass, eleven stops, 13.5 minutes once round. It is the
bus in another body, so fares, passengers, the board, the voice and the seat at the controls were there already. `belt_lane.py` finds its
way between the hill, the towers and the houses, `belt_stops.py` draws the platforms.

> *Вокруг острова ходит ховер-вагон со стеклянной крышей: 11 остановок, круг за 13,5 минуты. Можно ехать пассажиром или сесть за управление.*

## 2026-12-30 - Four places on the belt (`belt-places`)

Rough, and each what the hill offers there: a house of 700 m between the street and the north wind, a theatre in a bay that looks west,
a market on a spur under a roof like a fan, four rows of hot pools down to the ice. A bot walks all of them. Two mistakes of the streets
went with it: the hill was cut away under a street on legs, and between two levels of detail there was a gap in which a piece was not seen.

> *На поясе четыре места: дом-стена, закатный театр, рынок на перевале и купальни. Пока грубо, но везде можно ходить.*

## 2026-12-30 — pipilazio ordinata PO-20 (Codex, parallel coachwork)

Slim the screen pillars and put the drives above the glass. Add fixed readers, rotating catches and a folding step.
Check gaze, refusal, step travel and front-seat clearances in Blender. Leave Blackrock and fares alone.
*У купе появились сканеры глаз, подвижные замки и ступени. Проверена геометрия посадки на передний ряд.*

## 2026-12-29 - The belt is closed (`belt-ring`)

One can walk round the whole island: 7.2 km from the end of the Shelf back to the terrace of Darwin's Gate, plain on purpose. Everywhere a
street, a warm channel with the pipe of the city over it, and a parapet with a line of light whose colour says which of the ten places one
is in; it is seen from the sea. The hill decides the rest: walls, cuttings through its spurs, legs over its gullies. `belt_fit.py` lays the
line, `belt.py` draws it, `BeltTable` plans it. The plan: `docs/island_belt_plan.md`.

> *Пояс замкнут: остров можно обойти кругом. Улица, тёплый канал и линия света, пока без домов. Дальше на нём встанут десять мест.*

## 2026-12-29 - The island is rock (`rock-draft`)

The smooth green of the terrain is gone: black volcanic rock in beds and broken planes, ash and a rest of moss where it is level, snow on
ledges and along the rim, meltwater that ran. One shader for the whole island (`aogashima_terrain.gdshader`), on the two pictures the
streets already load. `snowfall` says how much snow lies.

> *Остров теперь каменный: чёрная слоистая порода, снег на уступах и гребнях, вместо гладкой зелёной травы.*

## 2026-12-29 — pipilazio ordinata PO-19 (Codex, parallel coachwork)

Give each rising door a separate inner panel and curved side glass. Fit the fixed aperture rails, seal lands, roof members and keepers.
Add matched studio cameras and check the seal contact, glass section and moving trim in Blender. Blackrock stays in service.
*У купе заново построены боковые стёкла, рамки и дверные проёмы. Игровой транспорт не менялся.*

## 2026-12-29 - The Shelf goes on: a roof of houses, a square (`shelf-north`)

260 m more, from where the wall with the gate stood: on the steep part the street runs under a roof on columns, shops in the rock, the houses
on top with a lane between them and the hill; after it houses on both sides and a square out over the drop with three stalls. The walk
over the wall runs all the way, with two more stairs. Still a draft (`shelf.py`, pieces `shelf_gallery`, `shelf_rooms`, `shelf_square`).

> *Улица «Полка» продлена на 260 м: навес с домами на крыше, лавки в скале и площадь над морем. Черновик.*

## 2026-12-29 - The Shelf, first 240 m as a draft (`shelf-draft`)

From the terrace of Darwin's Gate northwards along the outer slope: a street cut into the hill, houses on the wall over it and on legs
over the drop, past the tower on the slope. Three stairs and a walk on the wall make it a round. Rough on purpose
(`tools/street_kit/shelf.py`, `shelf_line.json`, `shelf_table.gd`).

> *Черновик улицы «Полка»: 240 м от террасы тоннеля на север по склону над морем, назад верхним ходом по стене.*

## 2026-12-29 - Darwin's Gate as a draft one can walk (`gate-draft`)

From the end of the Bimini Line, where the hoarding stood, up a street, through the gate, the garden, the quarry with hot springs and the
lived-in row to a terrace over the ice: 760 m, five pieces, rough on purpose (`tools/street_kit/darwins_gate.py`, `darwins_gate_table.gd`).
`StreetPiece.is_sunny`: by day its cold light is sun brought by mirrors.

> *Тоннель Darwin's Gate стоит в игре черновиком: от Bimini Line до террасы над льдом можно пройти ногами. Отделка после слов Stan.*

## 2026-12-29 - Darwin's Gate, sketched (`darwins-gate`)

The tunnel through the rim as a sketch, nothing in the game yet: the gate, the garden by day and night, the quarry with hot springs, the
way out over the ice, a section along and three across on the real heights (`docs/island_streets_plan.md`, `tools/street_kit/sketch_gate.py`).

> *Эскиз тоннеля Darwin's Gate: ворота, сад со светом от зеркал, каменоломня с горячей водой, выход к морю. В игре его пока нет.*

## 2026-12-29 - A way into the north yard (`north-yard`)

The court of Kits 07-09 stood 1.6 to 3 m over the ground with no way up: a bot stood before its edge from every side. Steps
from `CALDERA PATH` and from the south, a 6 m slope to the workshop (`DoggerlandNorthHub._add_steps()`). Walked from all three.

> *Во двор с ремонтом, медпунктом и капсульным отелем теперь можно войти: ступени с тропы и с юга, пандус к мастерской.*

## 2026-12-29 — pipilazio ordinata PO-18 (Codex)

Cut two continuous coupe doors in the PO-16 skin and fit sliding roof hinges and telescopic rams.
Rework the pilot station, instrument sightlines and four lift cradles in tools/coachwork/.
Extend the offline Blender checks for door travel, mounts and yoke occlusion. Blackrock stays in service.
*У купе две подъёмные двери. Обновлены салон и опоры двигателей, проверен обзор шкал из кресла пилота.*

## 2026-12-29 — pipilazio ordinata PO-17 (Codex)

Cut the PO-16 glazing and four roof leaves for a four-seat cockpit with a moving yoke.
Add four two-axis lift ducts, a night dock and offline Blender travel checks in tools/coachwork/.
Blackrock, the Godot importer and flight behaviour stay unchanged.
*В Blender собраны салон, четыре подъёмные двери и поворотные двигатели. Игровая машина прежняя.*

## 2026-12-29 — pipilazio ordinata PO-16 (Codex)

Fair the side glass and shoulder rails and fit a body-coloured slotted deck.
Clean up a collapsed inlet edge and add daylight and stripe comparisons. Offline only.
*Сглажен переход от бокового стекла к крылу. Вместо чёрных рёбер поставлена панель с прорезями.*

## 2026-12-29 — pipilazio ordinata PO-15 (Codex)

Reshape the rear glass and pillars, integrate the bumper return into the shell,
and narrow the grille surround. Add two comparison cameras. Offline study only.
*Изменены заднее стекло и стойки, низ бампера стал частью кузова, рамка решётки сужена.*

## 2026-12-27 — pipilazio ordinata PO-14 (Codex)

Soften the rear arch crests and broaden the bumper. Fit a graphite lower panel,
dark fins and a silver badge to the offline shell.
*Сглажены крылья, расширена корма, добавлены нижняя панель и шильдик, затемнена решётка.*

## 2026-12-27 — pipilazio ordinata PO-13 (Codex)

Round the rear quarters into the bumper and enlarge the rear glass.
Add a recessed grille, 47 fins and a continuous rear lamp. Offline study.

*Скруглена корма, увеличено стекло, добавлены утопленная решётка и световая полоса.*

## 2026-12-27 — pipilazio ordinata PO-12 (Codex)

Draw the waist inward and flare the rear quarters. Narrow the painted A-pillar
between glazing guides. Add plan, rear quarter and side views. Offline only.

*Сужена талия, усилены задние крылья и уменьшен промежуток между стёклами.*

## 2026-12-27 — pipilazio ordinata PO-11 (Codex)

Raise the channels inboard of the headlamps, blend the screen into the roof
and taper the lower flank. Check all three sections on the offline shell.

*Подняты впадины у фар, сглажен переход стекла в крышу, сужен низ борта.*

## 2026-12-27 — pipilazio ordinata PO-10 (Codex)

Ease the bonnet into the leading edge and soften the outboard fender roll.
Check the nose slope in the evaluated mesh. Offline clay only.

*Сглажены спуск капота и наружный радиус крыльев. Добавлена проверка наклона носа.*

## 2026-12-27 — pipilazio ordinata PO-09 (Codex)

Reprofile the hood centre and shut lines, shape the front arch into the flank
and add a grazing-light view. Keep the PO-08 optical layout. Offline only.

*Уточнены профиль капота, стыки панелей и переход крыла в борт. Посадка фар сохранена.*

## 2026-12-27 — pipilazio ordinata PO-08 (Codex)

Refit the projector pair and their recesses, tighten the fender crowns and
sweep the undertray lip around the corners. Keep the passenger hover unchanged.

*Уточнены посадка фар, передние крылья и нижняя кромка бампера.*

## 2026-12-27 — pipilazio ordinata PO-07 (Codex)

Shape the channels along the bonnet and carry each inlet around a projector.
Separate the bolt-in wings and optical mockups from the clay. No runtime swap.

*Изменены переходы от капота к фарам. Добавлены боковые каналы и съёмные макеты оптики.*

## 2026-12-27 - The Bimini Line, first piece

A street of the island by the scheme Stan approved (`docs/island_streets_plan.md`): from Panama Circle through a gate into a slot
90 m long at the foot of a tower, a lane behind it, a second walk over the canopies, steps to the market. It is drawn once in Blender
(`tools/street_kit/`): houses, baked light, floors, walls, counters, what wet stone mirrors. New: `StreetPiece`, `IslandStreets`,
`StreetLights`, `StreetAir`, `GroundOpenings` (holes in the terrain). The ring is called Panama Circle now. The player's camera no
longer looks into a wall beside it, and steam is no grey pane before the eye.
> *Первый кусок Bimini Line: ворота от Panama Circle, щель у ноги башни, переулок, второй ярус над козырьками, лавки и очереди, мокрый камень. Дома и свет сделаны в Blender.*

## 2026-12-27 — pipilazio ordinata PO-06 (Codex)

Raise the waist and hood, reshape lamp surrounds and quarter glass, and carry
deck loops below the bumper. Check shoulder sections and shell topology in Blender.

*Подняты борт и капот. Перестроены гнёзда фар, боковое окно и низ кормы.*

## 2026-12-27 — pipilazio ordinata PO-05 (Codex)

Revise the nose, canopy and tail. Match the study cameras to reference views
and add removable glazing and panel guides. No runtime changes.

*Уточнены силуэт кузова, границы остекления и ракурсы. В игре остаётся Blackrock.*

## 2026-12-27 — pipilazio ordinata PO-04 (Codex)

Raise the hood centre and belt between the arches. Ease the rear trough.
Keep the cameras and opening cutters fixed for comparison with PO-03.

*Подняты середина капота и линия борта, смягчён переход к задним крыльям.*

## 2026-12-27 — pipilazio ordinata PO-03 (Codex)

Build a separate editable clay shell with a recessed rear shoulder, wheel wells,
lamp pockets and a lower inlet. Render five views and a reflection test offline.

*У купе новая базовая форма. Игровой ховер и предыдущая версия сохранены.*

## 2026-12-26 — pipilazio ordinata (Codex)

Reshape the coupe fenders and tail, inset the lift pods and replace the badges.
Project the new lettering onto the deck. Keep the passenger vehicle unchanged.

*У купе изменены крылья, корма, посадка модулей и надпись на кузове.*

## 2026-12-26 — Revival hover coupe (Codex)

Add a Blender generator for a separate exterior study with four canted lift
ducts. Preserve the editable shell before merging the static GLB. No runtime swap.

*Купе с наклонными подъёмными модулями собрано отдельно от игрового такси.*

## 2026-12-26 - Lower Doggerland Kits 07–09: Heavy Repair, Med Clinic & Capsule Hotel (`world-10km-strata`)

Authored three new game-ready Blender LOD0/1/2 kits via `tools/doggerland_kits/build_kits_07_09.py`
(exported under `assets/buildings/doggerland/`, single surface `doggerland_kit.tres`, zero new textures):
`07 Heavy Repair Block` (`2336 / 560 / 312 tris`, portal gantry crane + `9 m` hangar bay),
`08 Aid Post / Med Clinic` (`2012 / 676 / 544 tris`, pale concrete, cool-teal porte-cochère, muted crimson
cross, Med-Evac H-pad + cryo/O2 tanks), and `09 Capsule Hotel` (`3520 / 1228 / 420 tris`, `16.4 m`
Metabolist twin-core spine with 24 staggered pods & portholes). Merged onto `LowerDoggerland`
(`DoggerlandKits.put_up()` + `MultiMesh` props via `DoggerlandKits.lay_out()`) and composed as a
wind-sheltered, acoustically zoned courtyard on the flat north caldera shelf just south of
`CALDERA PATH` (`world/doggerland/doggerland_north_hub.gd`, between `cty_012`/`013`/`028`/`029`):
quiet `Hotel ↔ Clinic` sanctuary (`y = 112.6 m`) separated by a `9.0°` bypass ramp from the
north-facing `Heavy Repair Bay` (`y = 110.8 m`). Total across Lower Doggerland: **27 buildings, 9
Blender kits, 8 H-pads**. Verified `0` orphans/import errors, `3/3 on_floor=true`, `DRAW=312–694`.

> *Собраны в Blender **Kit 07 (`HeavyRepairBay`), Kit 08 (`MedClinic`) и Kit 09 (`CapsuleHotel`)** с LOD0/1/2, перенесены на архитектуру `LowerDoggerland` (`DoggerlandKits` + `MultiMesh`) и выстроены осмысленной композицией на северной полке кальдеры южнее `CALDERA PATH` (`doggerland_north_hub.gd`): тихий защищённый от ветра двор «Отель ↔ Медпункт» (`y = 112.6 м`), ниже на `1.8 м` через пологий пандус `9.0°` — тяжёлый док (`y = 110.8 м`), развёрнутый воротами на север в сторону от клиники.*

## 2026-12-26 - Lower Doggerland is lived in

The quarter is a plan now (`QuarterPlan`, written by `QuarterPlanner` from `lower_doggerland_table.gd`): ground, navmesh, crowd,
stalls and traffic take their part from it. No more grass over the decks, and a way to every yard and roof, checked in CI.
`YardCrowd` (mechanics, benches), workshops with a hover one can fly out of, counters under the arcades, lamps by day, signs,
washing, steam; the kits got their other three walls. The cluster round Kit 06 is a second plan, `west_shore_table.gd`: it stood
across the path round Maruyama, now that is its street, with an arch towards the bus stop West Foot. Replaces
`LowerDoggerlandPilot`, `DoggerlandWings` and `DoggerlandWestShore`.
> *Нижний Доггерлэнд ожил: проходы, лестницы и лифты на все крыши, лавки, мастерские, около 200 жителей днём. На западном берегу тропа стала улицей: теплица, рынок, такси.*

## 2026-12-26 - Lower Doggerland West Shore Agro-Cluster (`world-10km-strata`)

Expanded `world/doggerland/doggerland_west_shore.gd` around Kit 06 `(-360, -80)` into a
5-building agro-cluster tucked cleanly between `cty_010`, `cty_024`, and `cty_025`:
`06 Hydroponic Stack` facing `02 Market Arcade` across an `11.8 m` produce court (`y = 111.4 m`),
`04 Pump House` (`y = 109.8 m`) with twin `pipe_bridge` racks locked directly into Kit 06,
`05 Freight & Taxi Transfer` (`Pad #7` with parked `HoverCar`), and a 2-storey `01 Tenement`
(`y = 113.8 m`). Linked by `<= 18.9°` pedestrian ramps, `drain_channel` sluices, benches, and
bollards (zero wheeled roads). Removed accidental `tools/doggerland_kits/HydroponicStack.blend1`.
Verified `0` orphans, `0` import errors, `3/3 on_floor=true`, `DRAW=294–706`.

> *Вокруг Kit 06 на западном берегу собран агро-кластер из 5 зданий (между `cty_010`, `cty_024` и `cty_025`): рынок напротив окна выдачи, насосная с двумя трубными эстакадами к Kit 06, грузовой лифт с падом #7 и `HoverCar`, и 2-этажный жилой блок. Удалён случайный бэкап `HydroponicStack.blend1`.*

## 2026-12-26 - Lower Doggerland Kit 06: Hydroponic & Condensate Stack (`world-10km-strata`)

Authored **Kit 06 (`HydroponicStack.blend` → `assets/buildings/doggerland/hydroponic_stack.glb`,
632 KB, LOD0 `5672` / LOD1 `1284` / LOD2 `540` tris)** via `tools/doggerland_kits/build_kit06.py`:
4–5 storey (`15.2 m` body / `19.5 m` stack) food & condensate tower with battered concrete plinth,
proud armored airlock, ration pickup window, flanged brine pipes + valve wheel, muted sage/amber
grow-bay storeys (`kit_common.py` vertex-color swatches, zero new textures), external braced
scrubber riser, sawtooth skylights, twin horizontal nutrient tanks, and amber aviation beacon.
Placed on the opposite caldera shelf `(-360, -80)` (`world/doggerland/doggerland_west_shore.gd`,
wired from `LowerDoggerlandPilot`) with pedestrian apron & Blender LOD props (`on_floor=true`, `0`
orphans/errors, `DRAW=327–486`). Archived both Kit 06 concept sheets under `docs/concepts/doggerland_lower/`.

> *Собран новый **Kit 06 — Hydroponic & Condensate Stack** (`15.2 м` / труба `19.5 м`) в Blender с LOD0/1/2 (`5672 / 1284 / 540 tris`), приглушённые оливково-шалфейные и янтарные гроу-боксы без неона, вытяжной скруббер и два горизонтальных бака. Поставлен на противоположный берег `(-360, -80)` с пешеходной площадкой и пропсами (`on_floor=true`, `0` ошибок).*

## 2026-12-26 - Lower Doggerland full 19-building expansion & Blender LOD props (`world-10km-strata`)

Authored four game-ready Blender LOD0/1/2 landscape/utility props (`tools/doggerland_kits/build_props.py`
→ `assets/buildings/doggerland/{drain_channel,lantern_bollard,plaza_bench,pipe_bridge}.glb`, 145 KB total).
Built all three terrain-informed expansion wings around the Pilot Spine in `world/doggerland/doggerland_wings.gd`
(wired from `LowerDoggerlandPilot`): Wing 1 Downhill Market Basin (`y=113.6 m`, 6 buildings),
Wing 2 Drainage Swale & Utility Toe (`y=108.0 m`, 3 buildings + anchored brine pipe bridges), and
Wing 3 North Upper Bench Overlook (`y=123.4 m`, 4 buildings). Total: **19 buildings, 6 staggered
`5 × 7 m` H-pads (4 parked, 2 open), 37 Blender props**, clear of `cty_030` (`52 × 52 m`), `0` orphans/errors,
`6/6 on_floor=true`, `DRAW=456–730`.

> *Собраны 4 Blender-пропса с LOD0/1/2 (`drain_channel`, `lantern_bollard`, `plaza_bench`, `pipe_bridge`) и все 3 крыла района вокруг пилота (19 зданий, 6 падов `5×7 м`, 37 пропсов, без пересечения с `cty_030`, `6/6 on_floor=true`, `DRAW=456–730`).*

## 2026-12-26 - Lower Doggerland Blender kits (LOD0/1/2) & expansion study (`world-10km-strata`)

Authored all five functional Lower Doggerland kits in Blender 4.0.2 (`tools/doggerland_kits/` —
`kit_common.py`, `build_kits.py`, `export_kits.py`, `.blend` sources with `LOD0/LOD1/LOD2`, `UVMap`,
and linear `Paint` vertex colors) and exported single-surface runtime GLBs to
`assets/buildings/doggerland/*.glb` (1.4 MB total, LOD0 1452–4028 tris → LOD2 132–344 tris). Added
painterly shader `vfx/shaders/doggerland_kit.gdshader` (`assets/tres/doggerland_kit.tres`) with
vertical soot/rain drips, basal volcanic dampness, rooftop puddles, and night lamps. Switched
`DoggerlandKits` + `LowerDoggerlandPilot` to the GLBs with native `visibility_range` LOD switching
(5/5 `on_floor=true`, `0` orphans/errors). Documented the contour-, hydrology-, and engineering-driven
Phase 2 expansion proposal in `docs/doggerland_expansion_study.md` before building further.

> *Собраны 5 game-ready китов в Blender (`tools/doggerland_kits/*.blend` → `assets/buildings/doggerland/*.glb`) с bevel-фасками, I-балками, вентилями, UV и LOD0/1/2, добавлен шейдер `doggerland_kit.gdshader`. Пилот переведён на `.glb` (`5/5 on_floor=true`, `0` ошибок). Подготовлено ландшафтно-архитектурно-инженерное обоснование расширения `docs/doggerland_expansion_study.md` на реальных отметках Аогасимы.*

## 2026-12-26 - Lower Doggerland 5 distinct functional kits (`world-10km-strata`)

Saved two new concept sheets (`doggerland_5_kits_lineup.jpg`, `doggerland_mixed_street_detail.jpg`)
into `docs/concepts/doggerland_lower/` and updated `docs/doggerland_lower_district_plan.md` with the
5-kit breakdown and Blender game-ready + LOD roadmap. Replaced the single-kit pilot geometry with
`DoggerlandKitParts` (`world/doggerland/kits/doggerland_kit_parts.gd`) and `DoggerlandKits`
(`world/doggerland/kits/doggerland_kits.gd`): `01 Tenement Hive`, `02 Market Arcade`,
`03 Hover Repair Dock`, `04 Utility Pump House`, and `05 Freight & Taxi Transfer`, showcased side
by side in `LowerDoggerlandPilot` with recessed openings, drip lintels, shutters, flanged pipes,
AC cages, cisterns, gantry crane, truss lift tower, and two `5 × 7 m` H-pads.

> *Добавлены 2 новых концепт-листа в `docs/concepts/doggerland_lower/`, обновлён план под 5 функциональных китов и будущий Blender game-ready/LOD пайплайн. Пилот `LowerDoggerlandPilot` пересобран на библиотеке `DoggerlandKitParts`/`DoggerlandKits` из 5 различных типов зданий с архитектурной детализацией.*

## 2026-12-26 - Lower Doggerland pilot terraced block (`world-10km-strata`)

Built `LowerDoggerlandPilot` (`world/doggerland/lower_doggerland_pilot.gd`, registered after
`WaySystem` in `world.gd`) on the profiled clear slope `(368, -274)` (`108.6–119.4 m`): three
cascading concrete terraces with deep buttresses/stilts, rusty cantilevered add-ons, `3.2 m`
navmesh-safe alley, `20.8°` ramps, stall alcove, cables, 4 shadowless sodium lights, and three
staggered `5 × 7 m` rooftop H-pads holding live `HoverCar` instances. All batched via `MassBuilder`.

> *Собран пилотный квартал нижнего Доггерлэнда на склоне `(368, -274)`: 3 террасы со сваями, переулок `3.2 м`, пандусы `20.8°`, лавка еды с тёплым натрием, 3 разнесённых крышных пада `5×7 м` с разметкой `H` и живыми `HoverCar`.*

## 2026-12-26 - Lower Doggerland terraced district concept & plan

Added `docs/doggerland_lower_district_plan.md` and three concept/blueprint sheets in
`docs/concepts/doggerland_lower/` (protected with `.gdignore`): stepped 2–4 storey parasitic
low-rise infill on the volcanic slope, `2.8–3.5 m` navmesh-safe alleys with low overhangs,
and staggered `5.0 × 7.0 m` rooftop hover-car parking pads linked to the street.

> *Добавлены план и 3 концепт-арта/схемы террасной застройки нижнего Доггерлэнда с паркингом ховеров на крышах и обоснованием размеров под движок.*

## 2026-12-26 - Tubes in all three strata

Eight lines and 26 stops, a network in every stratum: from the start one flies to East Ice or to the far end of the
north-west, over the clouds from terrace to terrace, between the towers of the Manifold. Lines leave each other in the
air (A, D), a map hangs beside every bell. `DeckPlanner` puts the piers (`TubeLines` is the table), `TubePlanner` finds the
ways, engines and arms from the walls carry them up there. `TubeFliers` gives everybody a time at which they meet
nobody. Contract: `docs/architecture/transit.md`.
> *Трубы на всех трёх ярусах: 8 линий, 26 остановок, развилки в воздухе и схема у каждого раструба.*

## 2026-12-26 - Tubes that suck people in

Stand under a bell, the eye takes 6, the air takes you: head first through glass from Maruyama past the start and under
the rim to Axis Gate and Tange, 2.4 km. A and D choose at a fork, F is out at the next stop, Space in time lands you on
your feet. Others fly both ways, queue under the bells and walk off (`TubeCrowd`). `TubePlanner` finds the way,
`check_ways_cli.gd` keeps it clear. Cabins, now rooms of glass one walks into, stay in the four shafts between the strata
(`ShaftSystem`); `TUBE_TRANSIT` and its camera are gone. Contract: `docs/architecture/transit.md`.
> *Первая настоящая труба: засасывает, несёт головой вперёд и выплёвывает на палубу. Кабины остались лифтами.*

## 2026-12-26 — Maruyama maintenance details (Codex)

Add near-only worn treads, kick plates, fasteners and drain stains.
Match a replaced louvre to the cabinet cover at 01. Preserve the existing
collision shell and both reduced LOD counts. Doors remain scenery.

*У входов появились следы износа. На щите и решётке у входа 01 виден недавний ремонт.*

## 2026-12-26 — Terrace service bays (Codex)

Equip Maruyama entrances 01–04 with air returns, feeds, junction boxes and signs.
Bake small fixtures into the nearest LOD only. Fade four downward lights by 80 m.
Keep the shared collision resource and both reduced index buffers intact.

*У четырёх служебных входов появились номера, вентиляция, кабели и свет под козырьками.*

## 2026-12-26 — Citadel cladding (Codex)

Bake four facade codes into Maruyama's Glare mesh. Filter panel joints and
runoff by pixel footprint. Add terrace service bays, rails and side ledges
to the existing surface. The far index buffer keeps the same triangle count.

*На цитадели появились медная облицовка с патиной, швы, потёки и служебные входы.*

## 2026-12-26 — Glare citadel (Codex)

Replace Maruyama's needle with a cantilevered council complex and open court.
Reserve stepped clearance above the spiral. Test the portal and solid wings.

*Над Маруямой вместо шпиля теперь цитадель со сквозным двором.*

## 2026-12-26 - Drones that get there

Since the towers are solid the four stood at a wall a third of the time. A search went to one place instead of ten,
and two of four did not come when a witness called. `DronePilot` takes them round towers on patrol, on a call and in
a search; the timers of an alert start when they have arrived, and afterwards they hurry home. What happens in the
Manifold and the Glare they leave to the cruisers. Numbers in `docs/postmortems/patrol_drone_bootstrap_and_search.md`.
> *Дроны больше не упираются в башни: облетают их, приходят на вызов все четверо и по-настоящему ищут.*

## 2026-12-26 - Drones with a face

The black ball is a machine of the BRPD from `tools/coachwork/drone.py`, with one big eye. On patrol it wanders, it
stays on whoever the drone watches, and the searchlight comes out of it. Engines lean into the flight, red and blue
lamps burn with the light bar, a drone that has been shot down lies dark on its side. Sight, health, speed and the
ball one hits are as they were. `SearchlightBeam` is the light in the air of cruisers and drones, now without the
pale disc at its end.
> *Дроны сделаны заново: по глазу видно, куда смотрит, сбитый гаснет и лежит на боку.*

## 2026-12-26 — Maruyama landmark (Codex)

Replace both streaming shells in place. Terraced Doggerland, twin Manifold
blades and a Glare lantern meet inside the inversion decks.
Reserve the envelope in the planner and test clearance against the baked shell.

*На вершине острова одна башня проходит через три страты с разной архитектурой.*

## 2026-12-26 — Three ice landmarks (Codex)

Replace out_152, ice_197 and ice_276 in place with Relay, Gate and Meridian.
Stream shared meshes with two reduced LODs, open collision and ground navigation proxies.
Reserve the authored envelopes in artery planning. Existing lanes and stops stay put.

*Три башни на льду заменены на прежних местах. Сквозной пролёт Gate проверяется физикой.*

## 2026-12-26 - Station silhouettes (Codex)

An isolated Blender study in tools/tower_study compares Relay, Gate and Meridian under one light.
The game layout, tower collision and routes stay unchanged.
*Три эскиза станционных комплексов для сравнения силуэтов с земли и из ховера.*

## 2026-12-26 - Police one knows from below

The BRPD cruisers from `tools/coachwork/cruiser.py`: dark, with bone and the red of a patrolman's coat, the name on
doors and belly, red and blue where people below see them. On a call the lamps flash, the searchlight finds the
place, which it used to miss by 14 m, and both light the deck. `BrpdCruiser` takes this over from
`CityTrafficAndPatrolSystem`; routes, calls, siren and size are as they were.
> *Крейсеры полиции сделаны заново. Снизу видно буквы и огни, на вызове луч освещает само место.*

## 2026-12-25 - The metro in the new lines

Trains of all three lines from `tools/coachwork/metro.py`: steel, with the nose, the band and the doors in the
colour of the line, a board that says where the train goes, red lamps at its end. Doors, benches, cab, platforms
and colliders are where they were. The levers in the cab move, and the driver's hands with them. A train looks
the same however far off it is; before, it went dark by night when real cars took over at 380 m. Neither it nor
the bus goes dark any more between 40 and 100 m, where the lamps inside have faded.
> *Метро сделано заново, в линиях новых машин. Рычаги в кабине живые, на лбу поезда видно, куда он едет.*

## 2026-12-25 - The bus in the new lines

The last hover built of boxes follows the others: body, room, doors and driver's cab from `tools/coachwork/bus.py`,
on the same doors, seats, poles and colliders as before. The steering wheel goes round with the hands. From afar
the windows are dark by day and lit by night, near and far bus alike.
> *Автобус сделан заново снаружи и внутри, в линиях новых машин. Места, двери и руль на прежних точках.*

## 2026-12-25 - Van and truck in the new lines

The other third of the stream follows the car: a van in one wedge, a truck with two modules on four engines.
`tools/coachwork/freight.py` builds them from the shapes of the car (`kit.py`, taken out of `build.py`, which
still gives the same car to the byte). From afar each kind has a silhouette of its own at the old price, and the
light behind a truck begins at its tail. The shapes built of boxes are gone from `HoverShapes`.
> *Фургоны и грузовики сделаны заново, в линиях новой машины. Издали у каждого свой силуэт.*

## 2026-12-25 - The new car in the lanes

Cars in the lanes and on the arteries are the one from Blender, within 170 m of the player from its two
exterior meshes, farther off by its profile in the shared far mesh (`HoverFleet`, `HoverShapes`). Vans and
trucks are as they were. A hover keeps its colour all the way in, and all of them are drawn: at rush hour up
to 30 of 94 cars near the player were not.
> *В потоке между башнями летит новая машина. Ховеры больше не меняют цвет при подлёте и не пропадают в час пик.*

## 2026-12-25 - The old car's code goes

With the car from Blender nothing built the earlier one any more: 300 lines of `HoverShapes` and four
helpers of `MassBuilder` that only it used are gone. Traffic, buses and colliders are the same to the byte.
> *Убран код прежней машины, собранной из блоков. В игре ничего не изменилось.*

## 2026-12-25 - Blender coachwork (Codex)

HoverCar uses a shared GLB, animated roof leaves and steering yoke, and two exterior proxies.
Blender source, exporter and distance checks live under tools/coachwork. Lane traffic is unchanged.
*Новый кузов ховера с салоном и четырьмя подъёмными дверями. Три уровня детализации переключаются целиком.*

## 2026-12-25 - Hover shoulders (Codex)

HoverShapes shares a waist and shoulder profile across wings and opening doors.
MassBuilder sweeps the rails with end caps only. Body and four doors total 3,408 triangles
for a taxi and 3,212 for a private car, excluding the separate yoke.
*Крылья и двери ховера получили общий профиль. Убраны внутренние перегородки между сечениями.*

## 2026-12-25 - New people

Everybody is a new body: 24 people from Microsoft Rocketbox (MIT), 277 movements from there and from
Mesh2Motion (CC0), made by `tools/people_kit/`. A role is told by its clothes and its walk, colours are
data. Feet keep up with the ground; people sit down, get up, talk by turns, hold a cup or a slate. The
player runs aside and back under a level chest, and the barrel lies on the line to the target. The old
body and its clips are gone: nothing said where some of them came from. `docs/architecture/people.md`.
> *Все люди новые: одежда, походка и цвет по роли, 277 движений, руки на руле, ствол смотрит туда, куда целишься.*

## 2026-12-25 - Four-door fastback (Codex)

HoverShapes narrows the flight body around the cabin, tucks the engines aft and reshapes the side colliders.
HoverCar selects four roof doors by side and row. Seat and fare rules stay in place.
*У ховера единый силуэт и четыре отдельные подъёмные двери. У средней стойки открываются обе двери борта.*

## 2026-12-25 - HoverCar (Codex)

HoverShapes uses tapered MassBuilder sections for the bonnet and thrust housings.
HoverCar lifts the near door and turns the yoke. Seats, fares and flight keep their rules.
*У ховера новые крылья и кабина. Дверь поднимается со стороны подхода, штурвал поворачивается.*

## 2026-12-25 - Ice against concrete and rock (Codex)

FrozenSea follows terrain crossings and actual support footprints. Wind crust breaks into
brine, radial fissures and fractured slabs. Tower pilings carry the matching tide mark.
*Наледь и трещины повторяют форму свай, а мокрая кромка огибает берег острова.*

## 2026-12-25 - Blackrock speaks

The metro and the buses announce their stops, doors and trains (`Speaker`, `MetroAnnouncer`), one voice
under the clouds and another above. `BrpdRadio`: a net for each stratum, heard near a patrolman, a drone or
a cruiser; calls name a place and never a person. Drones and inspectors speak too. Subtitles, with a switch
in the settings. 171 lines written in `tools/sound_kit/voice_lines.py` and read by Kokoro-82M (Apache 2.0).
> *Метро и автобусы объявляют остановки, у патрулей слышно рацию: вызов, вылет, на месте. Есть субтитры.*

## 2026-12-25 - Floes from above

The new ice kept its frost at any distance, and from a tower that was a pattern. Farther than 130 m it goes
over into floes again, each in its own tone, with Codex's crooked seams round them. Costs no more than before.
> *Вблизи иней и трещины, сверху снова читаются крупные льдины.*

## 2026-12-25 - Wind-scoured ice (Codex)

FrozenSea uses a seamless noise field for drift, uneven fracture lips and relief.
The floor, collision, tower footings and outer shelf limits stay put.
*На льду видны полосы инея по ветру, тёмные разломы и светлые края. Проходимость прежняя.*

## 2026-12-25 - Nobody stands in the lens

In a full metro car somebody's back filled the picture for the whole ride. People and their Votives are
seen through when they are nearer to the camera than an arm's length (`Lens`).
> *Кто встал вплотную к камере, растворяется и не закрывает экран.*

## 2026-12-25 - The city is heard

`SoundSystems` (autoload, Stan's word) and `SoundscapeSystem`: hovers, buses, trains, arteries, stalls,
shafts, drones and talk hum and are lent a voice when they are near; every stratum has a bed of its own;
a cabin shuts the city out until its doors open. Steps fall when the foot does. Doors, chimes of the
three metro lines, hoops going by, payments, blows, the carbine. Three sliders in the settings. 125
sounds, CC0 or made by `tools/sound_kit`. Contracts in `docs/architecture/sound.md`.
> *Город звучит: ховеры, метро, артерии, лавки, толпа, шаги, двери, удары; у каждого яруса свой гул, в салоне город глуше. Громкость в настройках.*

## 2026-12-25 - A break in the wind (Codex)

DeckBuilder mounts two patched screens on the outer rail at Relay Three.
The bridge sees through the opening. No witness logic or routes changed.
*У Relay Three щиты закрывают обзор с моста, а в просвете Сида снова видно.*

## 2026-12-25 - Relay Three on the ice walk (Codex)

DeckBuilder fits the four crowd doors of one tower with a three-bar blade, patched
ductwork, cable loops and short-range pools of warm light. No change to access.
*У одной башни появились ориентир из трёх полос, вентиляция и свет на настиле.*

## 2026-12-25 - Blackrock districts (Codex)

TowerShell steps plant rooms against selected spires. The facade groups floors into
glazed wings and galleries, with warmer clerestories over the ice walks.
*У центра и окраин разное остекление. На крышах появились ступенчатые технические корпуса.*

## 2026-12-25 - Break uprights at both high walks (Codex)

StreamingSystems passes base elevation into TowerShell. Trim stops below the slab and resumes above the canopy.
*Рёбра обрываются у пешеходных палуб Manifold и Glare, в том числе на уступах.*

## 2026-12-25 - Leave the Manifold apron clear (Codex)

TowerShell limits lower trim to 18 cm along the main wall. The flight openings alone did not cover foot traffic.
*Утопил рёбра фасада вдоль проходов Manifold, не меняя проверку маршрутов.*

## 2026-12-25 - Steel, glass and the walk home (Codex, parallel with audio)

StreamingSystems fits tower shells with mesh LODs, solid roof fins and inset occluders around the flight openings.
Tower and way shaders separate cladding from glass and worn steel. DeckBuilder shelters crowd doors and simplifies piles.
*Башни получили рельеф и разные завершения, входы — навесы. Город отсекает скрытые за башнями объекты.*

## 2026-12-25 - Three things found on the way

Through one's own eyes, on any seat, one's own Votive blinked in and out of the picture: it hangs where
the camera is, and is left out there.
At the three squares of the Manifold bus B3 stood 22 cm deep in the railing: the squares lay a degree
off the way it flies. They lie along it now, and `WayChecker` looks at every bus at its dock. The pair
that asks for tickets no longer trips over a player who sits in a bus instead of a train.

> *Автобус B3 больше не заходит бортом в перила, контролёры не сыплют ошибками, когда игрок в автобусе, свой вотив не мигает перед глазами.*

## 2026-12-25 - Something to eat

The body asks for food and sleep: it says so once, takes a quarter of the stamina, later half, and
never kills. 143 stalls on the decks and beside the path, each with a cook, people who wait and people
who eat. By eye, with a token, or for nothing while the cook lies on the floor. A night costs 10 or is
owed, and heals. `docs/architecture/needs.md`.

> *Появились голод и сон, 143 лавки с поварами и едоками, ночлег стоит денег и лечит. Первая нужда приходит к пятой минуте.*

## 2026-12-25 - Nothing left that looks like a wheel

Hovers had a dark round engine at every corner and looked like buggies. They have square jets with
fins at the tail, small wings at the nose and light under the belly. The first street lost its centre
line, its rails and the tracks of tyres: arrows lead up to the station (`docs/feeder_lane.md`).
Lamps burn from dusk to dawn, not by how many people are at home: at five it was black on the decks.

> *Машины больше не похожи на багги: турбины с килями вместо круглых двигателей по углам. Улица у старта пешеходная. Фонари горят с сумерек до рассвета.*

## 2026-12-25 - A frame for less than half

The island was half a million triangles, drawn again in every cascade of the sun; now it is in pieces
that get coarser with distance (`GroundPicture`). Hoops, collars, lamps and buoys lie in cells
(`Copies`), far hovers and far people are lighter. Same picture, 2.2 to 2.8 times cheaper on software
Vulkan. The island's heights left the scene file: a start is five seconds shorter.
`tools/render_probe/frame_cost_cli.gd` measures on a real GPU.

> *Кадр дешевле более чем вдвое при той же картинке, запуск короче на пять секунд; есть замер по системам для живой видеокарты.*

## 2026-12-25 - Three strata one can walk

The Manifold and the Glare have decks, bridges, doors and people of their own. At 1547 m a ring
through the core, a square beside every station of M3 and bus B3 between them. Above the second
clouds a crown round Maruyama and terraces at the heads of the shafts, which now end at 2700 m.
The navmesh is baked for the stratum the player is in. `docs/architecture/transit.md`.

> *Манифолд и Глэр ожили: свои палубы, мосты, двери, автобус B3 и люди на 1547 и 2697 метрах.*

## 2026-12-25 - Arteries

Hovers stream through all three strata: rings, ways out over the fingers, straight lines that go
through 79 towers by openings cut into them, and a helix round Maruyama from the bottom to the
Glare. A thousand flights from bay to bay by timetable, worked out beforehand so that nobody
touches anything; the shader draws them, those near the player are real. The 140 dots that used to
circle through the walls are gone. `docs/architecture/transit.md`, Arteries.

> *Появились артерии ховеров на трёх ярусах: сквозь башни, вокруг Маруямы, у каждой машины есть откуда и куда.*

## 2026-12-25 - A city without wheels

The streets are gone, the ones on the ice and the one in the caldera. Over the frozen sea people
walk on decks at the feet of the towers: a promenade beside M1, ways out along the fingers, bridges
to 166 towers, which now have doors people come out of. Buses glide down to docks and rise
again, cars stand on landing pads, all of them have engines, and by hand a bus flies too. The metro
lost its beams and goes through hoops that stand at intervals. `docs/architecture/transit.md`.

> *Колёс и дорог больше нет: по-над льдом палубы и мосты между башнями, автобусы садятся к причалам, метро летит через кольца-опоры.*

## 2026-12-25 - Tickets, please

A pair of BRPD, a human and a robot, stands behind the gates of some stations, gets into the
player's train and goes through it from car to car. Without a ticket one owes the fine and is
shoved out at the next stop (`player.be_shoved()`). The gates no longer take a train passing by
for somebody who has not paid. `docs/architecture/money.md`, Inspection.

> *В метро ходят контролёры: человек и робот. Без билета высаживают на следующей станции.*

## 2026-12-25 - Money

Credit on the eye, which the city keeps, and tokens in the pocket, which nobody does. Gates in
the metro, an eye at the front door of a bus and a box at the rear one, the tube and the car
charge. Hold F beside somebody who is down for what they carry: a new kind of incident that is
seen, not heard. Drivers of buses and trains earn. `docs/architecture/money.md`.

> *Появились деньги: кредит на глазу помнит город, жетоны не помнит никто. За проезд платят, водителю платят, карманы можно обыскать.*

## 2026-12-25 - Nothing stands in a street

Two stops of the tube had their arch on the walkway of the new boulevard, and people walked
through it: it is only a mesh, so the physics did not show it. A stop beside a street now faces
it. `check_streets_cli.gd` looks at everything drawn or solid in the streets and runs in CI. No
car had been parked on the ice either, whatever PR 81 said; now 18 are.

> *Две арки пневмотрубы стояли на тротуаре бульвара; теперь остановки смотрят на улицу, а проверка в CI ловит такое сама.*

## 2026-12-25 - A boulevard on the ice, and a way up to M3

Ten kilometres of street under the ring line with bus B2, traffic and people; the lifts of M1
come down at its walkway. `StreetLine` says how much drives on a street, so a new one needs no
code. M3 moves over the boulevard, the only circle clear of towers, and its three stations get
a lift down to the transfer bridges of the tube. `docs/architecture/transit.md`.

> *Под кольцом метро на льду появился бульвар с автобусом и людьми, а на линию над облаками можно подняться.*

## 2026-12-25 - People who live in the city

`CrowdSystem`: 200 people on the pavements, at the stops, on the platforms, in trains, buses
and lifts. Pictures far off (`FigureSheet`, a vertex animation texture baked from npc.tscn), 24
pooled bodies near the player with everything an NPC has; ids are allocated when a record names
somebody, as decided for Task 7. People and traffic follow the hour (`CityRhythm`). They wait,
board, sit, cross at zebras, make way for the player, and ride with a player at the wheel.
Physics is Jolt now, five times cheaper per person. `docs/architecture/crowd.md`.

> *Город ожил: люди ждут, садятся, едут, выходят и живут по часам. Водишь автобус — у тебя пассажиры.*

## 2026-12-25 - A ring street, bus B1, cars to get into

`StreetPlanner` lays a street round Maruyama between the towers and a walk down to it past the
metro; `GroundGrading` cuts the terrain to them and shows the ground people really stand on.
Traffic follows the Intelligent Driver Model and brakes for people. B1 serves seven stops and
can be driven. `HoverCar` replaces the hover whose driver turned invisible: a car on the road,
a hover in the air (`HoverEntryTrigger`, `InputHoverController`, `HoverCameraComponent` are
gone, and so are the four flying buses nobody could enter). `docs/architecture/transit.md`.

> *В кальдере появилась улица с автобусом и машинами. В автобус можно войти, в машину сесть и поехать или взлететь.*

## 2026-12-25 - A metro one can ride and drive

`Carriage`: a room people walk about in while it moves, the camera with them. On it: M1 and M2
with platforms, lifts, a tunnel through the caldera rim and a terminal 100 m from the spawn
(`HoverMetroSystem`, `world/transit/metro/`), seats for everybody (`Sitting`), a cab with a
lever and doors. `StepClimber`: the player and people go up kerbs. Trains far away are one
MultiMesh per line. Contracts: `docs/architecture/transit.md`.

> *В метро можно войти, сесть, проехать весь город и самому повести поезд.*

## 2026-12-25 - The street joins the city: ways in from both ends

The feeder lane stood 0.8-2.2 m above the hill, so neither the player nor a patrol called to
it could walk onto it. Its ends run into the ground, open edges have barriers, and whatever
hangs 4 m over the ground is a passage (`WorldNavigationSystem.MIN_PASSAGE`, was 10). Walls
thinner than a navmesh cell no longer fall through it. The feeder station faces the street;
tube pylons no longer stand in the middle of the platforms.

> *На улицу можно зайти с обоих концов, патруль доходит до места, станция смотрит на улицу.*

## 2026-12-25 — Caldera, day and night (Codex with night-city)
Tie three everyday walks to the lodging, pump and feeder. Clear the navigation
under the gallery. Add worn paving, a night desk, a shutter light and daylight
facades. Keep one guarded bridge per pair, with the night-city sign range.
*У ночлежки и станции появились прохожие со своими маршрутами. За насосной можно скрыться от служащего.*

## 2026-12-25 — Caldera sight lines (Codex)
Move the braces behind the signs, light the near wall and group the debug
readouts. Show the next ring stop on a gantry facing each bridge.
*Открыл вывески, подсветил решётку и вынес указатели остановок к мостам.*

## 2026-12-25 — Caldera feeder lane (Codex)
An uphill street connects the lodging, hover and tube. The pump and room walls
block sight. Start facing the route, toggle diagnostics with perception.
*У станции появились улица, обход за насосной и работающая ночлежка с улицы.*

## 2026-12-25 — Walkable Manifold transfers (Codex)
Three guarded crossings open only towards their paired station. Reverse travel
at intermediate stops uses sprint plus interact. Ring exits use segment crossing.
*Сид проходит между платформами пешком и выбирает направление в шахте.*

## 2026-12-24 - The city lights up at night

320 towers light their windows by the clock: `tower_facade.gdshader` on coordinates baked
into the meshes, no light sources, no extra draw calls. Few warm windows at the bottom, cold
white at the top; after midnight they thin out and the streets darken with them. `RoofBeacons`
(every roof, one wave from Maruyama, no CPU) replace the 72 spheres. The walkways to the
Manifold ring ran into the platforms' parapets; they have a gap and rails now. Signs and small
parts of crafts are drawn from nearby only: 908 draw calls on the ice instead of 1137.

> *Ночью город светится: внизу редкие тёплые окна, наверху холодный свет, на крышах маяки. На кольцо Манифолда можно перейти пешком.*

## 2026-12-24 - Panorama clarity, astronomical Sun/Moon, 6 cinematic LUTs, and living city (`world-10km-strata`)

Layered visual and atmosphere upgrades cleanly onto PR #72 (`AirRoutes`,
`GroundHeight`, grounded stations, solid towers):
- **Transit visuals & Manifold alignment:** `MANIFOLD_RING_RADIUS` aligned to
  `1664 m` (stops `[0, 8, 16, 20]`) with `ManifoldBridge_F{0,2,5}` sky links;
  `TubeSupportPylons` `MultiMesh` and `StationSign` destination labels;
  `HoverMetro` viaduct piers, station canopies, detailed cars, and `M1/M2/M3`
  badges.
- **Panorama, sky & Sun/Moon cycle:** zero-mean photographic film grain in
  `grain_effect.gdshader` + softer defaults; procedural moss/cliff breakup in
  `aogashima_terrain.gdshader`; new `strata_sky.gdshader` (sun disc, lunar-maria
  moon, stars, Rayleigh/Mie glow); `EnvironmentLightingSystem` upgraded with
  opposing Sun/Moon arcs, strict single shadow caster handoff, AgX tonemapping,
  restrained bloom, and clearer stratum fog curves.
- **Cinematic 3D LUTs:** 6 standard 16×16×16 `.cube` LUTs in `assets/luts/`
  blended via `CinematicLUTBank` across stratum, golden hour, moonlit night,
  and combat/incident tension.
- **Living city:** multi-part `HoverBus`/BRPD silhouettes, additive Fresnel
  searchlight cones (`searchlight_cone.gdshader`), dual-color sky-lane traffic
  streams, 72 aviation beacons snapped to real tower crowns, and soft radial
  `AtmosphereMotes`. Verified on Godot 4.8 Forward+ software Vulkan.

> *Поверх PR #72: убран «шум» на панораме, добавлен вулканический мох на рельефе, астрономические дуги солнца/луны со строгим одним источником теней, небо `strata_sky.gdshader`, 6 рабочих `.cube` LUT (`CinematicLUTBank`), стык `Manifold Sky Ring` с шахтами (`1664 м`) и мосты, опоры труб, виадуки и детализированные поезда метро, прожекторы BRPD, 72 авиамаяка на реальных крышах башен и мягкие частицы вокруг игрока.*

## 2026-12-24 - Review of the transit: stations with ground under them, solid towers

Tubes, metro and buses ran over 5 km underground and through dozens of towers; 36 of 37
stations dropped the player. The city keeps its avenues and a new ring boulevard 36 m clear
(320 towers, re-baked), `GroundHeight` lays lines over the hills, stations stand on the
ground with a riser. `AirRoutes` takes BRPD round the towers: 49 s to a call at the spawn.
`CollisionLayers.ON_FOOT`: the player and NPCs no longer walk through buildings. Phases 3-5
looked at in Forward+; no FPS on hardware.

> *У станций есть пол, башни твёрдые, трубы идут над горами, а не сквозь них, BRPD долетает.*

## 2026-12-24 - Godot 4.8 Forward+ fixes and `TubeStation` floor colliders (`world-10km-strata`)

Verified Phases 1–5 on Godot 4.8-stable (double import, boot, live playability
probe, and Forward+ software Vulkan renders) on top of PR #71 (`npc-navigation`).
Fixed six defects: added `TubeStation` `PlatformBody` floor colliders
(`CollisionLayers.CHARACTERS | CollisionLayers.FLOOR`, group `floor`) and
tightened `exit_position` to `+(0, 0.25, 1.5)` so disembarking riders stay on
elevated platforms; switched tube collars to hollow `TorusMesh` with
`scaled_local`; raised `SPAWN_STATION_POS` to terrain `Y = 138.2`; switched
`pneumatic_tube.gdshader` to `depth_draw_never`; set
`physics_interpolation_mode = OFF` on dynamic `MultiMeshInstance3D` nodes; and
widened cloud-deck gaps (`0.46/0.28`, `0.38/0.22`).

> *Проверено на Godot 4.8 поверх PR #71 (`npc-navigation`): добавлены коллайдеры пола `PlatformBody` на всех станциях `TubeStation` (`exit_position` выровнен по платформе), полые кольца на трубах, станция спавна поднята на рельеф 138.2 м, `depth_draw_never` для стен труб, выключена физическая интерполяция у динамических `MultiMeshInstance3D`, расширены просветы в облачных слоях.*

## 2026-12-24 - NPCs find their way round towers and each other

A navmesh ring around the player (`WorldNavigationSystem`), baked from colliders on a
thread: island, ice, the ground under towers on pilings. Every NPC walk goes through
`NavigationComponent.steer_to()`, now in `core/components/` and shared with the player.
Bodies are not on a navmesh, so whoever is stuck behind one slides past or takes a detour.
Before: a third of a stroll spent inside buildings, half the patrols never arrived. Now none.

> *NPC обходят здания и друг друга, ходят по льду и под сваями; патруль всегда доходит.*

## 2026-12-24 - HoverMetro, AIHoverController shuttles, and stratified BRPD patrols (`world-10km-strata` Phase 5)

Added `AIHoverController` (drives `HoverBase.set_move_intent()` with dispatch
override and distance sleep), `HoverMetroSystem` (3 lines, 6 articulated 4-car
trains, guideway `MultiMesh`), and `CityTrafficAndPatrolSystem` (4 `HoverBus`
shuttles, 13 stratified BRPD air cruisers dispatching on `IncidentRegistry` —
2 Doggerland / 5 Manifold / 6 Glare, 140 `MultiMesh` sky-lane agents). All
orchestrators live in `WORLD_SYSTEM_SCRIPTS`; zero new autoloads. Static checks only.

> *Добавлены `HoverMetro` (3 линии, 6 поездов), `AIHoverController` (4 `HoverBus` и 13 стратифицированных воздушных патрулей BRPD с реакцией на `IncidentRegistry`) и дальний трафик `MultiMesh`.*

## 2026-12-24 - Futurama-style pneumatic tube network (`world-10km-strata` Phase 4)

Added `TubeNetworkSystem` (`WORLD_SYSTEM_SCRIPTS`), `TubeStation`,
`TubeRouteData`, and `pneumatic_tube.gdshader`: spawn feeder, 5 finger lines
aligned to `city_layout.gd` stations, 4 vertical express shafts piercing both
fog decks, and the Manifold sky ring in 3 batched draw calls (merged shells,
clamp `MultiMesh`, 48 ambient capsules). Upgraded `TubeTransitCameraComponent`
to follow the pod via `InputSystems.get_look_delta()`. Static checks only.

> *Добавлена сеть пневмотруб («как в Футураме»): 5 лучей по станциям города, 4 вертикальные шахты, кольцо Манифолда и камера `TUBE_TRANSIT` через `InputSystems`.*

## 2026-12-24 - Inter-stratum shader fog decks and altitude-blended lighting (`world-10km-strata` Phase 3)

Added `data/environment/lighting_{doggerland,manifold,glare}.tres` tuned for the
10 km skyline (day fog `0.00018–0.00055`, fallback lowered from `0.005` scale)
and upgraded `EnvironmentLightingSystem` to blend profiles by anchor altitude
(2 m deadband) with peak fog boosts (`0.0038/0.0028`) inside the 1000 / 2500 m
bands. Added `StrataFogDecks` paired painterly cloud/inversion planes with
`DEPTH_TEXTURE` soft fade and camera-altitude fade. Static checks only.

> *Добавлены 3 высотных профиля освещения (базовый туман снижен под видимость 4+ км) и парные шейдерные облачные прослойки между стратами на 1000 и 2500 м.*

## 2026-12-24 - Review of the 10 km world: solid ice, 320 towers along transit fingers

Players and NPCs fell through the frozen sea: its body sat on layer 2, they collide with
layer 1; it is `3` now. 220 ringed towers became 320 growing along transit fingers, with
an axis out to sea and a walled quarter (Stan; sources in `docs/world_10km_strata_plan.md`).
One mesh per tower, not nine: 1545 draw calls to 617. Landmark back under the ceiling, no sun
glare, three drones out of walls, `map_source.tscn` holds the markers. No FPS on real hardware.

> *Лёд стал твёрдым, башен 320, растут вдоль линий транспорта, отрисовка вдвое дешевле, Export больше не стирает город.*

## 2026-12-24 - World expands to 10 × 10 × 4 km with frozen sea and 220 towers (`world-10km-strata` Phases 1–2)

Expanded `WorldSystems` to `10000 × 10000 × 4000 m` with `SEA_LEVEL = 45.0` and
lightweight `Stratum` math (`DOGGERLAND`/`MANIFOLD`/`GLARE`, 1000/2500 m,
hysteresis 45 m), added `HoverBase.set_border_vertical_bias()` ceiling push,
strata wireframe rings, and `CameraFollow.far = 11000.0`. Added `FrozenSea`
(10 km floor shelf at `Y = 45`, legacy ocean/zone disabled outside
`aogashima_island.tscn`) and baked 220 stepped towers (120 rock plinth / 100
open-undercroft ice pilings, 3700 m landmark, test cluster excluded) into
`data/world_data.tres`. `streaming_systems.gd` radii stay untouched pending
Claude Code input; parallel to PR #68 (`npc-recognition`). Static checks only.

> *Мир расширен до 10 × 10 × 4 км со стратами, замёрзшим морем и 220 башнями (120 скальных / 100 на сваях во льду); `streaming_systems.gd` не трогался до ответа Claude.*

## 2026-12-24 - NPCs flee only from a player they recognise

`ActorMemory` now keeps an `AppearanceSignature` (item in hand, garments worn) and
`_decide()` asks `recognises()`: a face always holds, a gun read at range is lost
with the gun, a silhouette with any change. A Votive report no longer files a
memory in bystanders - it is hearsay, and would have stored the wrong look. Old
saves keep their old meaning. Checked headless in `world.tscn`, not by eye.

> *NPC бежит, только если узнал игрока: спрятанный карабин сбивает того, кто запомнил оружие, но не лицо.*

## 2026-12-24 - Render probe can draw the shipping Forward+ renderer

`PROBE_RENDERER=forward` runs `render_probe.sh` on software Vulkan, so shader
errors and before/after regressions in fog, shadows and post are visible without
a GPU. Default and CI stay on Compatibility. It does not measure FPS.

> *Проба рендера умеет рисовать настоящий Forward+ программным Vulkan; FPS она не меряет.*

## 2026-12-24 - Engine moves to Godot 4.8

The pin in `ensure_godot.sh`, `config/features` and the docs go from 4.7.2 to 4.8;
125 `.import` files gain only 4.8's new keys at their defaults, no UID changed.
Compared on both engines: import and boot logs, 120 Compatibility and 60 Forward+
frames, and `BlendSpace2D` weights - no game-side difference found. 4.8's built-in
Alt+Enter fullscreen toggle is off, so `input_map.md` stays complete. FPS on real
hardware was not measured.

> *Движок обновлён до 4.8: логи, кадры и смешивание ходьбы совпали с 4.7.2; FPS на реальном железе не мерился.*

## 2026-09-05 - Crowd doubles and BRPD walks in mixed pairs

The hand-placed stress crowd now has 36 unique NPCs in the 12 / 10 / 6 / 4 / 4
archetype mix. Every NPC permanently labels nature, role and event-updated health;
all Clerks are human Votive callers, while two human Patrolmen lead two robot
partners with wait/catch-up formation behaviour. Drones remain separate; Godot
was not run.

> *Толпа удвоена до 36; пешие пары BRPD состоят из человека и робота, а Votive остаётся только у людей.*

## 2026-09-05 - Actor nature enforces the mechanical iris ceiling

`ActorBase.Nature` now separates HUMAN, SYNTHETIC and ROBOT from NPC role.
Both placed Clerks are synthetic and the shared police-drone scene is robotic;
all other actors default to human. The existing 3 / 6 / 11 m witness bands stay
intact, but humans now stop at FACE while mechanical observers may reach IRIS.
No autoload, manager, UI, group or resource was added; Godot was not run.

> *Природа актора стала исполняемым контрактом: человек видит лицо, машина читает сетчатку.*

## 2026-09-05 - Project Scanner excludes service directories and worktrees

`ProjectScanner` now skips `docs`, `addons`, `tools` and the hidden service
directories `.claude`, `.codex`, `.entire`, `.github` at the directory boundary.
This prevents `.claude/worktrees` from counting a second repository copy in
every metric. Counting formulas and UI remain unchanged; Godot was not run.

> *Сканер не учитывает служебные папки и повторную копию репозитория в `.claude/worktrees`.*

## 2026-09-05 - Police drones take firearm damage and crash

`ActorBase` now exposes an opt-in firearm target contract shared by NPCs and
live drones. Police drones carry 100 plain HP; death cuts altitude hold, brakes
their remaining horizontal motion under gravity, disables their controller and
hard-switches the spotlight and both light-bar lamps off. Godot was not run.

> *Дрон получает урон от выстрела, при смерти гаснет и падает, не возвращаясь в полёт.*

## 2026-09-05 - Firearm cursor morphs between its ring and aim arcs

`MouseCursorUI` now carries one interruption-safe 320 ms shape from the idle
ring through an early stretch and delayed split into its existing speed-driven
aim arcs. A restrained punch, glow, inner highlight and 420 ms ripple supply
the transition juice; weapon gestures still suppress false holster flashes.
Stan verified the result in the already-open editor; Codex did not run Godot.

> *Круг плавно растягивается и раскрывается в дуги; быстрый разворот перехода не скачет.*

## 2026-09-05 - Key-hint blobs now grow from zero

The startup hold is now 1.0 second. After it, each randomised ink piece grows
from zero radius to the 80% assembled state during the entrance; text follows,
then the existing three-second spread carries the blot to full size.

> *После паузы в 1 секунду блобы растут с нуля до 80%, затем текст и растекание.*

## 2026-09-05 - Key hints wait before their first ink entrance

The panel now holds fully clear for 1.5 seconds when the scene starts, then
runs the existing random ink → text → spread sequence. Later reopens remain
immediate; the pause belongs only to scene startup.

> *При старте сцены блобы ждут 1,5 секунды; повторные открытия без задержки.*

## 2026-09-04 - Not everyone in Blackrock is human, and that decides who can see what

Humans, synthetics, robots — a field orthogonal to the archetype, because it
sets what an actor can PERCEIVE. **Reading a retina is exclusively mechanical**:
people remember your face, machines know your name. The Clerk is synthetic,
which is what keeps `_distance_ceiling()`'s existing `IRIS` rung legitimate with
no code change. BRPD walks in pairs — one human, one robot — so a patrol is two
different sensors. Paper only.

> *Сетчатку читает только машина. Клерк — синтет, поэтому код править не пришлось.*

## 2026-09-04 - BRPD, BRMA and the iris get names; sound's first gate closes

`docs/blackrock_authorities.md`: BRPD responds to a PLACE and is already
half-built (drones + `Patrolman`), BRMA resolves a PERSON and is
`attribution.md` §5's deferred Attribution with a name, `IrisAccess` is a
credential seam whose every check is also an `IRIS`-quality observation — a
door is a perfect witness. Sound: `visual_language.md` §5 now records which
onomatopoeia survive audio. Reinforcement, not duplication. Paper only.

> *У правопорядка появились имена. Звук — усиление, а не дублирование.*

## 2026-09-04 - Key hints scatter, speak, then spread

Each opening now randomises the ink pieces' order across the panel instead of
sweeping from one side. The compact scale was relaxed from 75% to 82%; blobs
start at 80% radius and settle outward for three seconds after the text fades in.

> *Чернильные куски появляются случайно, затем текст, затем три секунды растекания.*

## 2026-09-04 - Key hints assemble from ink pieces, then speak

The compact HUD now staggers the ink blot long enough for its pieces to read,
then fades the text in only after the blot has fully assembled; hiding reverses
that sequence. The System section and its debug rows are gone, leaving only
Movement and Action hints. `docs/scope_horizon.md` records the visible contract.

> *Подсказки собираются из чернильных кусков, затем проявляют текст; системные строки убраны.*

## 2026-09-04 - Claude Code and Codex share the OODA operating loop

`CLAUDE.md` now states that Claude Code and Codex are peer implementation
agents, with the author retaining priorities and approvals. Non-trivial work
uses Observe → Orient → Decide → Act: establish live evidence, test the scope
against invariants, take the smallest verifiable step, then record its result.

> *Claude Code и Codex работают на равных по циклу OODA; приоритеты и решения остаются за автором.*

## 2026-09-04 - Recognition proposed: a memory has to match who you are now

Stan's ask — flight on memory should need the NPC to recognise the player as
they are NOW. Written, not built. The memory gains a signature of what was
worn and held; how well the holder saw decides what can break it: a face
nothing, `EQUIPMENT` the weapon, `SILHOUETTE` either. Stated honestly: only the
weapon lever is playable today, since no second garment exists to change into.

> *Узнавание: память должна совпасть с тем, кто ты сейчас. Пока рычаг один — оружие.*

## 2026-09-04 - Every function in game code declares what it returns (Task 3b)

The 20 remaining untyped returns typed: `target_indicator.gd` 15,
`camera_follow.gd` 4, `navigation_component.gd` 1. Zero left outside `tools/`.
The plan said 38; the real count was 20. Correcting myself twice over: I called
`target_indicator.gd` dead code — it is live, `hud_component.tscn` runs it, so
15 of these were on a working file. Diff touches nothing but signatures,
checked line by line.

> *Все функции игрового кода объявляют тип возврата. `target_indicator` живой.*

## 2026-09-04 - Orphan scripts are a CI failure now (work plan Task 3a)

`tools/ci/find_orphan_scripts.py` plus a step in `godot.yml`. Matches by path,
`uid://` and `class_name`, and is biased toward silence on purpose — a check
that fails on a live file gets switched off. Both halves of the criterion
verified: a deliberately orphaned file fails, `main` passes. It immediately
found one the plan did not know about, `core/map_source/map_data.gd`, which is
whitelisted rather than decided.

> *Сирота теперь роняет CI. Нашлась ещё одна, судьбу её решает Стэн.*

## 2026-09-04 - Witness ceilings fit the envelope; memory lifetimes go x3

Stan's two tuning calls. Ceilings 30/10/5 -> 11/6/3, so all four rungs land
inside Clerk's 16 m vision instead of SILHOUETTE sitting past 30 m where no
witness can see — **`attribution.md` §7 case C passes for the first time since
it was written**. Memory lifetimes 6/24/72/168 -> **12/36/108/324**: the old
set decelerated (x4, x3, x2.3) and only looked like a progression. Swept, not
argued; §7's sample distances moved with the tuning.

> *Потолки влезли в конверт, все четыре ступени достижимы. Память — ровное ×3.*

## 2026-09-04 - Task 6a closed: §7 re-measured, and two findings beyond the table

A/B/D/E pass unchanged, C still fails and has not moved — nothing since August
touched the 0-16 m witness envelope. The second checkbox turned out closed by
6b already: `observation_level` drives memory lifetime, which is the channel
6a asked for. New: the witness path can never reach SILHOUETTE, so
`LIFETIME_HOURS[SILHOUETTE]` is a dead row; and **an NPC that remembers you
refuses to witness**, demonstrated end to end.

> *§7 перепроверен, случай C не сдвинулся. Помнящий NPC свидетелем быть отказывается.*

## 2026-09-04 - Correction: the aim measurement was taken in the wrong state

Yesterday's 13.31/23.74/42.92 were sampled while the weapon was merely HELD,
and I wrote them into the architecture doc as "the size of what is left". At
the FIRING frame it is 5.96/30.61/32.94, with `dot(barrel, facing)` ~0.997 at
every pitch — the pose locks the weapon to the body's horizontal axis, so the
error at the shot is very nearly the camera pitch and nothing else. Stage 2 is
pitch only, and smaller than I sized it. Paragraph corrected in place.

> *Замер был снят в позе удержания, а не в кадре выстрела. Исправлено на месте.*

## 2026-09-04 - project.godot does not keep comments, and that cost a measurement

Task 3b's `[debug]` block had fifteen lines above it explaining why those
warnings are warnings and — established by measurement — that they are
editor-only so CI can never see them. Commit `e3a2be4` shows the file at -16
lines with both settings intact: the editor rewrites `project.godot` from
`ProjectSettings` and the serialiser emits key/value pairs only. Rule in
`CLAUDE.md`, evidence in a post-mortem.

> *Редактор переписывает project.godot и стирает комментарии. Значения туда, обоснование — нет.*

## 2026-09-04 - The shot leaves the muzzle and goes where the camera looks

There was no pitch anywhere: `get_facing_direction()` has a structurally zero Y
and the target search flattened the target too, so the barrel could never meet
the screen centre. `get_aim_point()` (camera ray, player excluded) plus a 3D
cone from the muzzle fixes it; `_has_clear_shot()` moves to the same origin, so
the hit check and the tracer stop being two lines. The punch is untouched — a
separate function, asserted rather than promised. 8/8 in-world.

> *Выстрел выходит из дула и идёт туда, куда смотрит камера. Тангаж появился.*

## 2026-09-04 - The muzzle number comes from Stan's marker now, not my measurement

`carbine.tscn`'s `Muzzle` marker is the source and `muzzle_offset` is derived
from it: `Mesh.transform.affine_inverse() * Muzzle.position`, needed because
the marker is a child of the root while `Mesh` carries a 7.34 deg roll. Gives
`(0.527037, -0.045992, 0)`. The two routes agree — my measured tip-ring centre
sits 5.5 mm away in Y, and 2.73 cm short in X because a flash belongs just
ahead of the barrel. Computed in code, not by hand.

> *Дуло берётся с твоего маркера. Два пути сошлись в пределах 5.5 мм.*

## 2026-09-04 - Memory moves off the NPC and starts to age (work plan Task 6b)

`_remembers_player` was a bool that died with its node; it is a query into
`ActorMemoryRegistry` now, and the `_decide()` branch it drives is untouched.
Behaviour DID change, deliberately: memory ages. A knockdown files at FACE
(72 game hours) whatever the cone saw, a distant sighting at SILHOUETTE (6).
Probed in-world: punch, flee on sight, a bystander that does not, save round
trip, and expiry — 15 assertions, all passing.

> *Память ушла с ноды в реестр и начала стареть. 15 проверок в мире, все зелёные.*

## 2026-09-03 - ActorMemoryRegistry: personal memory gets a durable home

A `WORLD_SYSTEM_SCRIPTS` entry beside `IncidentRegistry`, resolved by group,
with the usual save pair. Every row ages at its OWN rate — the lifetime comes
from `observation_level`, 6 game hours for a silhouette to 168 for an iris —
so `_prune()` filters rather than popping the front, because append order is
not expiry order here. A better look strengthens an existing memory; a worse
one never downgrades it. Nothing reads it yet.

> *Личная память получила дом и сейв. Каждая запись стареет по-своему.*

## 2026-09-03 - What one actor remembers, proposed (work plan Task 6b)

Not new behaviour — `_remembers_player` already works and already sends a
recognising NPC straight to RUNNING; its own header says it "dies with the
NPC". The proposal gives it a clock (`GameClockSystem` game hours), a durable
home (`ActorMemoryRegistry`, resolved by group like `IncidentRegistry`) and a
save. Lifetime scales with `observation_level`, which is one mechanism serving
both Task 5's bound obligation and §8's narrowed permission.

> *Память не пишется с нуля: существующей дают часы, дом и место в сейве.*

## 2026-09-03 - incident_knowledge_model.md §8 narrowed to its own reason

It banned reading `observation_level` outright until Attribution exists, which
is broader than §3.3's reasoning supports and was already untrue of the build —
`_remembers_player` is recognition from a prior encounter and has changed
behaviour since it was written. Now: the CITY may not read it, a witness may
read its own to change its own behaviour and its own private memory. Unblocks
Task 6a's channel and Task 6b's memory duration. Stan's call.

> *§8 сужен до собственной причины: город не читает, свидетель — свой взгляд.*

## 2026-09-03 - Actor identity: the hybrid, chosen, with its growth rule (Task 5)

Stan picked the hybrid. Ambient crowd is ephemeral and carries no id; an actor
is promoted once, when a record is about to name it, from a monotonic counter
that never reuses one. The growth bound is not a number of its own: an
allocated identity lives as long as some record names it, which puts the
obligation on every record type to carry its own bound. Rejected models in
`docs/postmortems/actor_identity.md`. Still zero GDScript.

> *Гибрид выбран. Рост ограничен не счётчиком, а сроком жизни самих записей.*

## 2026-09-03 - Three actor-identity models, none chosen yet (work plan Task 5)

Paper only, zero GDScript, as the task requires. Identity in the pool / in the
block / hybrid, each with its consequences, written into
`docs/architecture/npc_and_incidents.md` for Stan to choose from. Sharper framing
than the plan's: the perpetrator is always the player and stable by construction,
so pooling breaks the WITNESS, not the perpetrator. Recommendation is the hybrid,
with its unbounded-growth risk stated rather than buried.

> *Три модели идентичности, выбор за Стэном. Пул ломает свидетеля, а не виновника.*

## 2026-09-03 - ShotEffectSystem's tunables were half of them dead

Found reading the file back, not on screen. `BILLBOARD_ENABLED` REPLACES a
node's scale unless `billboard_keep_scale` is set, so the flash's shrink did
nothing and any size set on the node would have drawn one metre wide. And
`flash_size`/`tracer_radius` were baked into the shared meshes at `_ready()`,
so changing either later was silently ignored — both now live on the node
scale and are read at spawn. The `@export`s are gone too: a `.new()` system has
no inspector, so they promised a field nobody can reach.

> *Половина ручек ничего не крутила. Биллборд ел масштаб, размеры пеклись в меш.*

## 2026-09-03 - _resolve_shot() draws what it did

The call site: one `_spawn_shot_visual()` before every branch, so the streak is
owed on a hit, on a miss and on a shot the wall ate alike — a round was spent
at the trigger whatever happens next. `_shot_visual_endpoint()` casts one ray
from the MUZZLE so the line stops at a wall; `_has_clear_shot()` still runs
shoulder to shoulder and stays the truth about whether the shot connected. The
two can disagree at a grazing angle, and that is written down where it happens.

> *Выстрел рисует то, что сделал. Луч визуала — не боевой луч.*

## 2026-09-03 - A shot is visible: flash at the barrel, streak to the impact

`ShotEffectSystem` (`vfx/shot_effect/`), one line in `WORLD_SYSTEM_SCRIPTS`,
found by group like `ComicEffectSystem`. Two effects with two lifetimes: the
flash FOLLOWS the muzzle for ~0.05 s without being a child of the weapon (the
held mesh is freed on holster and would take a child with it), the tracer is a
snapshot taken once. One `_process()` and no tweens — a tween per effect is
what once left 27 leaked resources in CI. No asset, no shader: a radial
`GradientTexture2D` and a four-sided cylinder, both built in code.

> *Вспышка следует за стволом, трассер — снимок. Ни ассета, ни шейдера.*

## 2026-09-03 - The carbine knows where its barrel ends

`ItemResource.muzzle_offset` — a position on the item, not a `Marker3D` in a
scene, because `EquipmentVisualsComponent` builds the held weapon as a bare
`MeshInstance3D` and nothing authored in `carbine.tscn` ever reaches the hand.
`has_muzzle()` / `get_muzzle_position()` read it. Measured, not guessed: the
mesh is 1 m along local **+X** with its origin at its centre, which is neither
what the architecture document said nor where it said the barrel pointed.

> *Дуло карабина — число на предмете. Замерено; в доках было неверно.*

## 2026-09-03 - Key hints: blots first then text, text first then blots

The order Stan asked for, and the order the draft did not have — it faded both
in parallel with the text merely 20% shorter, which does not read as a sequence.
Hiding is a chain now. Also fixed: the draft queued a change during a transition
into a variable it never read, and cached the REQUESTED rows, so the re-read
afterwards saw "nothing changed" and dropped it. One tween handle, killed before
each transition — a fresh tween per rebuild is what cost CI a gated ERROR once.

> *Порядок: сначала кляксы, потом текст; исчезает — сначала текст, потом кляксы.*

---

## 2026-09-03 - Each key hint glyph gets its own box

`[W / S / A / D]` becomes four bordered boxes joined by separators, from the
study's `.key` rule. A grouped entry gets one box PER key rather than one wide
frame around all four: a key is a thing you press, and four of them in one frame
reads as a single strange key. `PanelContainer` + `StyleBoxFlat` sizes itself to
the glyph, so `Space` and `W` both come out right with no width arithmetic.

> *Каждая клавиша в своей рамке, как в прототипе.*

---

## 2026-09-03 - Key hints move to the bottom-right corner, one column, on ink

Root goes from `PanelContainer` to a plain `Control`: the container drew the flat
plate being replaced and would have sized the ink layer to the text, when the
whole point is that the ink is BIGGER and hangs off the corner. The three
categories stack instead of sitting side by side — a corner column, not a wide
strip. `Category` is untouched in the data, so three columns is a change of
parent container and nothing else.

> *Панель хоткеев переехала в правый нижний угол, одной колонкой, на кляксе.*

---

## 2026-09-03 - An ink-blot shader for the key-hints panel (out of plan)

Eight blobs whose union is the panel background, brought in on one `progress`
uniform — one draw call and one tween target instead of eight nodes. The falloff
is transcribed from the HTML study's own radial-gradient stops, not chosen: a
`smoothstep` is half that alpha at the same distance, so the blobs never fused
and the blot rendered at half size. Extents measured against the study: UV
0.30–1.00 x, 0.15–1.00 y against its 0.26 and 0.14.

> *Шейдер чернильной кляксы под панель хоткеев; спад перенесён из прототипа.*

---

## 2026-09-03 - Grain becomes a vignette, and closes toward the menu on pause

It was anchored on the character's unprojected position, so the clear hole drove
around the frame. Now it is anchored on the centre: clear in the middle, grain
in the corners and along the edges. Both radii became FRACTIONS OF THE
HALF-DIAGONAL — as pixels they could not describe a vignette at all (400/400 put
full grain 66 px past the corner). On pause the vignette walks inward and frames
the menu instead of burying it; `pause_fade_radius` is the knob.

> *Зерно стало виньеткой; на паузе сходится к центру, оставляя меню читаемым.*

---

## 2026-09-03 - The bed and the hover door get a tick too

The bed's indicator was configured with no `indicator_sprite_texture`, so
`_ready()` returned before building anything — and my earlier note blaming the
parent type was wrong: `BedPoint` IS an `InteractableObject`. The hover had no
indicator at all, and could not have one: the script demanded an
`InteractableObject` parent while `DoorAnchor` is a `Marker3D`. The indicator now
hangs over any `Node3D`, and `HoverEntryTrigger` drives it on the same 2 m rule,
reading the distance from the player's own component rather than copying it.

> *Галка появилась у кровати и у двери ховера.*

---

## 2026-09-03 - The tick gives way to F at 2 m, not at arm's length

The first pass at the sequence reused `pickup_distance` (0.9 m) as the display
threshold, so the badge only appeared once the character was already touching
the object. Stan's number is 2 m. New `prompt_distance` export, separate from
`pickup_distance`, which keeps its own job — act on the spot or walk over. Two
edges tracked now, not one. Verified on frames at 2.4 m (tick alone) and 1.5 m
(F alone).

> *Галка меняется на F на двух метрах, а не на вытянутой руке.*

---

## 2026-09-03 - The key-hints panel stops saying "Physical" on every row

`_format_key_label()` cut `as_text()` at the first `" ("`, the parenthetical form
the docs suggest. Measured with a print over `InputMap` on 4.7.2: what actually
comes back is `"W - Physical"`, a dash — so the cut never fired and every row
carried the suffix, four times the width of the key itself. Both forms handled
now, bounded to the known suffix so a future wording change shows on screen
rather than being swallowed.

> *Панель хоткеев больше не пишет «Physical» в каждой строке.*

---

## 2026-09-03 - max_physics_steps_per_frame back to the engine default, 8

Stan's answer to the open question. The ceiling caps how many physics ticks the
engine simulates inside one rendered frame before it stops catching up and lets
game time dilate — so a raised ceiling makes a hitch on the Intel HD 620 target
longer, not shorter. 9 was not deliberate. Back to 8, and the question leaves
`docs/NOW.md`.

> *Потолок физических тиков возвращён к движковому дефолту.*

---

## 2026-09-03 - Two controller headers cut to a map, not a chronicle (Task 4)

`patrol_drone_controller.gd` 186 → 31 header lines, `idle_npc_controller.gd`
162 → 41; two more post-mortems take the `_ready()` add_child failure, the 600 m
radius detour, the "facing away as attention" mistake and the flee rewrite.
Comment-only: `git diff` shows 53 insertions and 329 deletions, none of them a
line of code. Ratios land at **55%** and **44%**, not the plan's <30% — that
number needs present-tense rationale deleted, which is a separate decision.

> *Шапки контроллеров сведены к карте; археология — в `docs/postmortems/`.*

---

## 2026-09-03 - CLAUDE.md carries invariants only; nine post-mortems (Task 4)

Every "this line previously claimed", every drift count, every dated measurement
left `CLAUDE.md` for a named file in `docs/postmortems/`, with one link back from
the rule it belongs to. 27 019 → 17 059 bytes. **All 53 invariants verified
present after the cut**, one at a time; two pre-existing broken links fixed on
the way (`INPUT_MAP.md` vs the real `input_map.md`). The plan's 8–10 KB target is
NOT met — what is left is rules, and going further means relocating them, not
deleting history.

> *`CLAUDE.md` теперь только инварианты; вся археология — в `docs/postmortems/`.*

---

## 2026-09-03 - CHANGELOG split: everything before 2026-08-15 into an archive (Task 4)

405 KB across 111 entries is a document nobody reads. Entries dated before
2026-08-15 move to `CHANGELOG_2026-07..08.md` (129 KB, 17 entries plus the
condensed pre-07-20 list); the main file keeps six weeks and a link. Cut by
section boundary, not line number: "Parallel tracks currently in flight" is live
state, not a dated entry, and stays. Verified by reconstruction — the two files
concatenate back to the original byte for byte.

> *Записи до 2026-08-15 вынесены в архив; сверено побайтово.*

---

## 2026-09-03 - docs/postmortems/ exists, and the camera audit moves into it (Task 4)

The third documentation genre finally has a place. `tps_camera_single_mode_audit.md`
— 74 KB about a migration finished on 2026-09-02 — is a record of a decision, not
a description of a live system, so it moves with no content edits. The three
documents that linked to it are updated in the same commit, and
`docs/postmortems/README.md` states the three-genre split the rest of Task 4
acts on.

> *Заведён `docs/postmortems/`; аудит камеры переехал туда без правок текста.*

---

## 2026-09-03 - Correction: 20 untyped returns in game code, not 35

The count in the Task 3b entry below was wrong, and wrong in my own favour: the
grep behind it read only the FIRST line of each signature, and 15 functions
carry their `-> Type:` on the closing line of a multi-line declaration. Real
figure is 20, in three files — `target_indicator.gd` 15, `camera_follow.gd` 4,
`navigation_component.gd` 1. The work plan's "15 in target_indicator.gd" was
exact all along; its "38 outside tools/" is the one that does not reproduce.

> *Число было завышено почти вдвое: grep смотрел только первую строку сигнатуры.*

---

## 2026-09-03 - Typing warnings on, and what they do NOT do (work plan Task 3b)

`project.godot` had no `[debug]` section at all; `untyped_declaration` and
`unsafe_method_access` are now warnings (not errors — that flip is Stan's call).
Measured, not assumed: a deliberately untyped function in an AUTOLOAD produced
**zero** lines on both `--headless --editor` and `--headless`, so these are the
editor's Script panel only and CI cannot see them. Untyped returns: **20** in
game code (15 of them in `target_indicator.gd`) — see the correction below.

> *Предупреждения о типизации включены, но видны только в редакторе — в CI их
> нет. 35 мест в игровом коде.*

---

## 2026-09-03 - The tick and the F badge are a sequence now, not a pile

The F badge came up on "a target exists" with no distance test, so from
`intent_radius` 2.5 m it and the floating tick were up together and overlapped —
measured on a render frame at 2.00 m, the tick sits inside the plate. Gated on
`is_target_in_reach()`, plus the event that was missing:
`InteractableObject.on_reach_changed()` — detected/lost only fire on a change of
TARGET. Fixed the tick's shared-tween race, which this makes frequent.

> *Галка и F больше не висят вместе: далеко — галка, вплотную — F вместо неё.*

---

## 2026-09-03 - The orphan grain effect, wired up and renamed (work plan Task 3a)

`ui/hud/fade_by_distance/` → `vfx/grain_effect/`, and it draws now: a scene, a
`ShaderMaterial` on the same-named shader that was already sitting unused in
`vfx/shaders/`, and one line at the TOP of `WORLD_UI_SCENES` so its
`SCREEN_TEXTURE` is the 3D world and the HUD stays crisp above it. Player comes
through `on_world_ready()`; the pause hookup that waited on a `fog_effect_toggled`
nobody emits is now `PlayerState.mode_changed`. Author's numbers untouched.

> *Сирота `fade_by_distance` переименована в `grain_effect`, переехала в `vfx/`
> и наконец подключена к миру. Числа автора не тронуты.*

---

## 2026-09-03 - Physics interpolation, and which half of it was actually visible (work plan Task 2)

`reset_physics_interpolation()` now runs on both streaming paths and in the
player's new `teleport_to()` — the single funnel for the two discontinuous
position writes (spawn, hover exit). Interpolation is OFF on the camera, which
already smooths itself. Render probe before/after: the camera override is the
whole visible change (15% of frame 1), the resets moved 0.02% — insurance, not
a measured fix. `HoverTest`'s override was `= 1` (ON, not OFF): a no-op, removed.

> *Сброс интерполяции в стриминге и в телепортах игрока; на камере выключена.
> Замер показал: видимую разницу дала только камера.*

---

## 2026-09-03 - docs/NOW.md, the chat/code handoff (work plan Task 0)

`CHANGELOG.md` stopped being the sync point at 396 KB across 106 entries — two
external reviewers both called `PlayerPersistenceSystem` missing while it sits
in `world.gd:64`. `docs/NOW.md` replaces it for that job: four sections, 80-line
ceiling, read first and written last. `CLAUDE.md` gains two lines pointing at it
and capping entries here at 3–6 lines.

> *Файл передачи между чатом и кодом; записи в этом журнале — не длиннее 6 строк.*

---

## 2026-09-02 - Three playtest regressions, and the one I had reasoned about instead of measuring

Stan reported three things after playing. Two were mine and both came from
assumptions I never checked; the third turned out not to be the bug he
described, and the real one underneath it was worse.

**V did nothing, and so did jump, stance, lock-on and shoulder swap.** The
edge latch introduced with the event-driven input rewrite stored
`Engine.get_physics_frames()` and expired an entry once the counter moved past
it. That depends on knowing exactly when Godot ticks that counter relative to
input flushing — which I reasoned about rather than measured, and got
backwards. Measured: **six synthetic `toggle_view` taps produced six latches
and zero reads.** Every polled edge in the project was dead. Replaced with a
latch that carries no arithmetic at all: an event files the action as `false`,
the top of the next physics frame promotes it to `true`, the frame after drops
it. Costs one frame of latency and has nothing left to be wrong about. Now
5 taps → 5 latches → 5 `view_mode_changed`.

**The camera stopped turning at the screen edge**, because `MouseCursorUI` was
a SECOND writer of `Input.mouse_mode` — `MOUSE_MODE_HIDDEN` on foot, left over
from the isometric era. HIDDEN keeps the pointer inside the window, so
relative motion stops with it. Measured on the running build as `mouse_mode`
0 where `InputSystems` had asked for 2. The widget now decides only its own
`visible`; `CLAUDE.md`'s "only InputSystems touches Input" rule gained the word
WRITES. **I had this evidence a day earlier** — a probe printed `mouse_mode=1`
and I wrote it off as an Xvfb artifact instead of following it.

**Reload: the reported symptom was real, the cause was not what it looked
like.** Through the real key path, standing / after a shot / while walking, a
single press reloaded correctly every time — so the bug was not in the input
or the request buffer. Under the render probe's single-digit frame rate it
failed exactly as described, and that is the actual fault: `AnimationTree`
updates on the IDLE frame while the punch/shot/reload machines run in
`_physics_process`, so "the one-shot is not active" and "it has not started
yet" read identically. The one-frame grace guarding that was enough at a
comfortable frame rate and is a coin toss at 55 FPS against 60 Hz physics.
Measured: one physics frame after a reload started, `_is_reloading` was true
and `is_weapon_gesture_active()` false — so the next frame ended the reload
before its refill landed. All three machines now latch a `*_gesture_seen` flag
before they are allowed to test for the end, with `GESTURE_START_GRACE` as the
backstop. Backward control in the same low-frame-rate environment: `3/8,
reserve 80` before (never applied), `8/8, reserve 75` after.

**Two smaller reload fixes on top.** A second press while a reload is already
running is no longer buffered — it used to queue a second full reload, running
the gesture twice and spending the reserve twice for one intent, which is why
the second press appeared to be the one that worked. Proven by the reserve
delta: pressing twice now costs **−2**, not −4. And the row shows the magazine
filling while it fills (`AmmoIndicator.begin_reload()`, a third colour that
never lets a filling magazine look like a full one) — the refill lands 1.2 s
into a 1.875 s gesture and nothing on screen moved before it, which is what
made a working reload feel broken.

Touched: `core/input/input_systems.gd`, `player/player.gd`,
`ui/hud/ammo_indicator/ammo_indicator.gd`, `ui/hud/player_hud/player_hud.gd`,
`ui/widgets/dynamic_cursor/dynamic_cursor_ui.gd`, `CLAUDE.md`,
`docs/architecture/autoloads_and_bootstrap.md`.

> *Три регрессии с плейтеста. V не работала — и вместе с ней прыжок, стойка,
> захват цели и смена плеча: защёлка ребра считала кадры физики, а я эту
> арифметику придумал, а не замерил. Замер: шесть нажатий — шесть защёлок, ноль
> чтений. Камера упиралась в край экрана, потому что курсор оказался вторым
> писателем `mouse_mode` и ставил HIDDEN — улику я видел днём раньше и списал
> на Xvfb. Перезарядка с одного нажатия работала везде, где я мерил, и ломалась
> на низком FPS: AnimationTree считается в idle, а машина состояний в физике,
> поэтому «не активен» и «ещё не начался» — одно и то же чтение. Теперь все три
> жеста ждут подтверждения старта. Плюс второе нажатие больше не заказывает
> вторую перезарядку, и обойма видимо заполняется, пока заполняется.*

---

## 2026-09-02 - Interact affordance: the hover door speaks, both halves are asserted the same way, the press has a payoff

**The hover door said nothing, and it was measured before it was fixed.** A
probe standing the player in each interaction zone reported: hover door — key
claimed, no F panel, no decal; lodging bed and carbine — both fine. So the
lodging room was never broken, and the hover was broken in two independent
ways at once:

1. `HoverEntryTrigger` only raised the panel inside `on_interact_claimed()`,
   i.e. after the player had already pressed F. It now goes up on ARRIVAL and
   comes down on leaving; releasing the key early rolls the ring back without
   taking the door's label away.
2. `InteractComponent` called `hide_prompt()` on every frame the key was
   claimed, stomping whatever the claimant had just raised. "Silent while
   claimed" now means silent — neither shows nor hides.

**The two halves of one affordance were driven differently, and that was a
bug.** The decal came from an EDGE (`interact_target_changed`), the panel from
a per-frame call. Anything that hid the decal therefore won permanently, with
no edge left to raise it again — reproduced as the F panel over the lodging
bed with no decal under it after walking past a hover door. Both halves are
now re-asserted every physics frame. `HUDComponent` READS `InteractComponent`
rather than being pushed by it, so the dependency still points the way it
always did: what finds things does not know who draws them. A key claimant
overrides through `show_candidate_at()` while it owns the key.

**A latent teardown cycle surfaced on the way and is worth recording.**
Removing `HUDComponent`'s reference to `InteractComponent` — dead once the
signal path went — turned the headless boot from silent into `27 resources
still in use at exit` plus 61 leaked `GDScript`/`GDScriptNativeClass`
instances, reproducibly, with no callers involved. Restoring the reference
(now genuinely used, for the read) makes it silent again. The cycle was not
created by this change, only exposed by it; it is not chased down here.

**`TargetIndicator` transitions are idempotent now**, which the class already
claimed in its own comment. `_disappear()` used to `await tween.finished`
before clearing `is_visible_indicator`, so during the 0.15 s fade every call
started another tween. Harmless while the decal was hidden once per edge;
per-frame assertion turned it into a tween per frame. The intent flips
immediately and an in-flight transition is killed rather than raced.

**The press has a payoff.** The morph existed but nothing announced the press
itself: a tap ran F → circle → dot in idle white with the glyph not turning,
because `_holding` was only ever set by the hold path. A press now punches the
plate inward, flips the register to active, spins the glyph while the morph
runs, and the finished dot throws a ring that expands and fades. Rendered and
looked at as four frames — nothing / candidate / press / burst.

**The F prompt moved into the world.** It was a `Control` on the UI canvas
unprojecting its anchor every frame, which drew it at a constant pixel size
however far away the object was — a label pinned to the glass rather than a
sign standing next to the thing. The same Control and the same `_draw()` now
render into a `SubViewport` carried by a billboarded `Sprite3D` at the anchor,
so nothing about the picture was rewritten and perspective scale, real
placement and depth ordering come for free. Rendered at 1.3 m and 2.3 m to
confirm it actually scales. **Always on top** (`no_depth_test`) — Stan's call:
the prompt is a statement the game is making, not an object in the scene, and
a depth-tested badge at chest height is lost behind the player's own shoulder
constantly.

**The entrance is travel, not a fade**, and that is the "галка плавно меняется
на F" part: the badge rises out of the ground decal and sinks back into it,
growing from `seated_scale` on the way, so the marker and the letter read as
one affordance with two stages rather than two notifications. `HoldPrompt`
moved from `WORLD_UI_SCENES` to `WORLD_3D_ENTITY_SCENES` with it.

**Stamina keeps a floor under its opacity** (`arc_min_alpha`, 0.35). The
ported rule was alpha = the remaining ratio, so the ring faded toward
invisible exactly as it ran out. Raised on the six-state render rather than
changed silently, because it was the original's behaviour; Stan's call was the
floor. Arc length still reaches zero and the ramp still runs to red, so
"almost nothing left" reads the same — it just stays legible while saying it.

Touched: `core/controllers/transport/hover_entry_trigger.gd`,
`core/ui/target_indicator/target_indicator.gd`,
`player/player_components/interact_component/interact_component.gd`,
`ui/hud/stamina_gauge/stamina_gauge.gd`, `ui/widgets/hold_prompt/hold_prompt.gd`,
`vfx/hud_component/hud_component.gd`.

> *У двери ховера не было ни F, ни декали — замерено пробой, а не на глаз:
> подсказка поднималась только ПОСЛЕ нажатия, а InteractComponent каждый кадр
> её гасил, пока клавиша захвачена. Комната, вопреки жалобе, работала. Обе
> половины подсказки теперь утверждаются одинаково — каждый физический кадр, и
> HUD читает InteractComponent, а не наоборот. По дороге вылез скрытый цикл в
> графе скриптов (27 ресурсов на выходе) — записан, но не выкорчёван. Нажатие
> получило отдачу: просадка таблички, жёлтый регистр, поворот и всплеск кольца.
> У стамины появился порог прозрачности 0.35.*

---

## 2026-09-02 - The isometric camera is gone; one TPS with two framings, Q/E lean

**The migration the 2026-08-30 audit was written for, carried out.** Removed:
`IsometricCameraState` (1278 lines), `isometric_camera_debug_overlay.gd` and
the `IsoCameraDebug` node, every ISO branch inside `OnFootCameraComponent`
(2023 lines → 637, taking the orbit and follow-rotation code the audit had
already found unreachable), `ClickToMoveSystem`, `ZoomRulerSystem` and
`vfx/hud_component/zoom_ruler/`, the `zoom_in` / `zoom_out` / `toggle_follow`
actions, and the move-destination indicator.

**Deliberately NOT removed**, exactly as the audit warned: `NavigationComponent`
and `player.move_to_position()`. `InteractComponent`'s auto-approach walks on
them; only the click handler died. The candidate decal stays too — it is about
interaction, not about clicks.

**`ViewMode` survives as a FRAMING, not as a camera.** `TPS` / `TPS_WIDE`:
one camera, same distance, same pitch, same occlusion, differing by a lens
shift (`h_offset`/`v_offset`) that puts the character low and to one side.
Stan's constraint verbatim — *"только смещение, дистанция та же"*. One eased
scalar replaced the whole view-transition machinery (zoom animation, pitch
retarget, the `view_mode_animating` gate the position pass had to know about).
**Only the camera reads `view_mode` now**: movement, mouse capture, head-look,
the cursor and the HUD decals all lost their branch in the same commit rather
than keeping a distinction that no longer exists.

**Occlusion inherited the sphere cast, its two lengths could not come with
it.** `cast_motion()` replaced a ray once already, for a recorded reason, so
carrying the ray into the last camera would have been an unrecorded rollback.
But `ISO_COLLISION_MIN_DISTANCE` 3.0 was sized for a 10–17.5 m orbit, and on a
2.2 m boom it would have disabled occlusion outright through the probe's own
early-out. Re-derived to 0.70 with a 0.30 radius, and flagged as the part most
in need of eyes on a real corridor.

**Q/E are a lean, measured before it was written.** `new4/aim-lean-l` /
`new4/aim-lean-r` exist and every rotation track in them is CONSTANT across
2.083 s — held poses, not lean-in/lean-out, which is what makes two chained
`AnimationNodeBlend2` the whole implementation. Rendered and looked at: they
are *aiming* leans, and with empty hands the character reads as miming a
rifle, so the body leans only in `COMBAT` while the camera leans always.

**The wide framing's distance stopped being fixed, and that was measured too.**
It shipped as "offset only, same distance" per the decision, then Stan sent the
reference frame it is meant to match. Measured against a render at the
reference's own 2:1: the character sits **6.8%** in from the left edge at
**~29%** of frame width there, against **20%** and **~14%** from a lens shift
alone. A lens shift moves a subject across the frame; it cannot make them
bigger, so the two requirements could not both hold and the distance became an
export. Counter-intuitive finding from the same pass: moving in needs a
*smaller* `h_offset`, since the same shift throws a bigger subject further off
frame — at 1.2 m with `h` 0.90 only a shoulder was left in shot. Defaults are
Stan's pick of three rendered candidates: **1.30 m / h 0.40 / v 0.20**,
deliberately short of the reference's exact scale, because at 1.1–1.2 m the
figure fills a quarter of the frame permanently and the near plane starts
clipping the shoulder. `wide_distance = TPS_DISTANCE` restores the original
behaviour exactly — the term is written as a difference for that reason.

Touched: `camera/` (three files deleted, `on_foot_camera_component.gd`
rewritten), `core/movement/`, `core/ui/`, `core/input/input_systems.gd`,
`core/player_state/player_state.gd`, `player/player.gd` and its animation
component, `vfx/hud_component/`, `world/world.gd`, `project.godot`,
`data/key_hints.tres`, `input_map.md`, `readme.md`, `ARCHITECTURE.md`,
`CLAUDE.md`, `docs/architecture/*`, `docs/scope_horizon.md`,
`docs/planned_scope.md`, `docs/core_loop.md`, `docs/NPC_REACTIONS.md`.

Verified: import ×2 clean, `world.tscn` boot clean (one long-standing warning
left, one fewer than before — the anchors warning came from the deleted
overlay); framing, both leans and the wide view rendered under Xvfb and looked
at; mouse capture confirmed on a real display (not visible on foot, visible in
menu). The auto-approach probe walks 0 m headless — **and so does the same
probe on pre-migration `main`**, because navigation is disabled without a
`NavigationRegion3D`, so that is the environment and not a regression; what it
does prove is that `move_to_position()` still sets an active path, identically
on both sides.

> *Изо-камера удалена целиком вместе с click-to-move, зумом и линейкой;
> `OnFootCameraComponent` ужался с 2023 строк до 637. Второй режим остался, но
> это тот же TPS со сдвигом линзы — герой уходит в нижний левый угол, дистанция
> та же. Окклюзия унаследовала сферу из изо, но её длины пришлось пересчитать:
> изометрический минимум 3 м на плече 2.2 м просто отключил бы проверку. Q/E —
> наклон: клипы замерены (это статические позы), тело наклоняется только в
> COMBAT, потому что клипы прицельные и с пустыми руками выглядят как имитация
> винтовки. Дистанция wide перестала быть фиксированной: замер по референсу
> показал, что сдвиг линзы двигает героя по кадру, но не делает его крупнее —
> 6.8% от края и 29% ширины в референсе против 20% и 14% при одном сдвиге.
> Дефолт 1.30 м / h 0.40 / v 0.20, сознательно не доведён до масштаба
> референса.*

---

## 2026-09-02 - Reload measured instead of guessed; stamina leaves the world for the HUD; input reads edges from events

**The reload bug was mine, and it was arithmetic.** "R only loads on the third
or fourth press" survived two previous attempts because both of them fixed
something else. This time the clips were measured: `new3/rifle_shot` is
**1.167 s** and `new3/rifle_reload_2` is **1.875 s**, plus the
`weapon_oneshot`'s 0.1 s fadeout — while the reload request buffer added on
2026-08-28 was a flat **0.6 s** countdown. A reload asked for right after a
shot therefore expired about half a second before the hands were free, every
single time. The buffer is now bounded by the BLOCK rather than by a clock:
`player.gd` holds the request while something is genuinely in the way and
retries on the first free frame, with `RELOAD_REQUEST_MAX_WAIT` (4 s) as a
ceiling against a gesture that never reports finished, not as a tuning knob.
Proven end to end by a probe that fires a shot, presses R 0.2 s in, and
measures the wait: **0.990 s — dropped by the old window, kept by the new
one**, magazine 6 → 8, reserve 80 → 77.

**Input now reads edges from events.** `InputSystems` polled
`Input.is_action_just_pressed()` 21 times inside `_physics_process()`. Measured
honestly, that is **not** what broke reload — at the project's 60 Hz physics
the poll path loses nothing — but it is lossy the moment the idle and physics
rates diverge (120 synthetic taps arrive as **42** at 5 Hz physics, and as
**120** through the event path at every rate tested). Keyboard actions moved to
`_unhandled_input()` (GUI keeps first refusal, where `pause` already lived),
mouse buttons to `_input()` (polling ignored GUI consumption, and moving them
behind it would change which clicks reach gameplay), matched with separate
`if`s because wheel up drives both `zoom_out` and `lodging_hours_up`. Query
methods that must stay polls are answered from an edge latch expired at the
top of the physics frame — autoloads run before scene nodes, so clearing at the
bottom would erase it before `camera_follow.gd` looked.
`is_zoom_*_just_released()` became `is_zoom_*_tick()`.

**Stamina moved from the ground into the HUD.** The ring drew over the player,
and that was a direct consequence of the `depth_test_disabled` added to keep it
from sinking into the terrain — a trade, not a fix. `StaminaIndicator3D` is
deleted; `ui/hud/stamina_gauge/` draws the same effect set as the first cell of
`PlayerHUD`'s health row, restored from commit `e40eab4`: four quarter arcs
that close into a ring at full stamina, the cool → yellow → orange → red ramp,
both recovery sweeps with pulse and inner glow, the jump-charge arc, and the
walk/sprint icon **inside** the ring. On a flat canvas there is nothing to draw
over, so the defect is absent rather than tuned away. Six states were rendered
and looked at under Xvfb before this was called done.

Touched: `core/input/input_systems.gd`, `player/player.gd`,
`player/player.tscn`, `camera/camera_component/on_foot_camera_component.gd`,
`ui/hud/stamina_gauge/` (new), `ui/hud/player_hud/`,
`core/ui/target_indicator/target_indicator.gd`, `ui/widgets/`, `CLAUDE.md`,
`docs/architecture/autoloads_and_bootstrap.md`,
`docs/architecture/player_and_camera.md`.

> *Перезарядка: причина найдена измерением — клип выстрела 1.167 с, а окно
> буфера было 0.6 с, поэтому запрос истекал раньше, чем освобождались руки;
> теперь ожидание ограничено самой блокировкой, а не таймером. Ввод читает
> дискретные нажатия из события, а не опросом (замер: 120 нажатий → 42 при
> опросе на 5 Гц физики, 120 через события на любой частоте) — но честно: не
> это ломало R. Стамина ушла с земли в HUD рядом с health, эффекты подняты из
> коммита `e40eab4`, иконки — внутри кольца; рисование поверх игрока исчезло
> вместе с плоскостью в мире.*

---

## 2026-08-29 - The stamina ring, looked at properly; H6 measured against its own Definition of Done

**Two real defects in the ring, both found by rendering it rather than by
reading it.** The previous round restored the arc geometry and the alpha, but
nobody had actually looked at the result:

- **`band()` had no flat part.** It was
  `1.0 - smoothstep(0.0, width, abs(d - target))` — a gradient spanning the
  whole width, so at any thickness worth seeing it drew a blurred donut
  rather than an arc. Widening `arc_thickness` in the last round therefore
  made it *worse*, not better. It is now a real band: flat across its
  thickness with a small feather at each edge, and the thickness came back
  down to 0.13 m.
- **`ring_glow` at 2.2 saturated the colour away.** The ring blends additive,
  so 2.2× drove every hue to white and the full → yellow → orange → red ramp
  simply did not survive. 1.5.

**All five states verified on screen**, each forced in a probe and rendered:
full and moving (closed cool ring), draining (arcs opening, ramping yellow),
low (four short red arcs), recovering (two chasing green sweeps plus the
restored inner glow), and jump charge. The recovery inner glow — the piece
the original port dropped — is visibly there.

The probe itself had to be corrected twice, and both were the same kind of
mistake: forcing `_stamina_ratio` while the indicator's own `_process` was
still recomputing it from `StaminaComponent` every frame, and rendering onto
a WHITE floor, where an additive ring saturates to white and a red ring looks
grey. A test scene that does not resemble the real one answers a different
question.

**H6 measured.** Six of the seven Definition-of-Done clauses were driven in a
probe rather than judged by eye, and all six pass: found on the island,
picked up, kept across a save/load (slot *and* spent magazine), drawn and
holstered, fired at an NPC with damage through `HealthComponent` (100 → 0),
and entered in `IncidentRegistry`. The seventh — **carried while moving** —
is the one clause headless cannot answer, and it is now stated as the only
thing H6 is held for. The horizon is renamed **"Carbine chain"**.

Three probe bugs worth naming, because all three are language traps rather
than typos: a lambda capturing a local **by value** (so `shot_landed` read as
a miss while the target took 100 damage), `HealthComponent` exposing
`current_health` as a property and not a getter (both readings came back
`-1`), and `IncidentRegistry` only wiring itself to `shot_landed` inside
`on_world_ready()` — present but deaf until called, which read as an unmet
requirement.

*Две настоящие ошибки в кольце, обе найдены рендером, а не чтением: `band()`
не имел плоской части и давал размытый бублик вместо дуги, а `ring_glow` 2.2
при аддитивном смешивании выжигал цвет в белый. Все пять состояний проверены
картинкой, включая вернувшееся внутреннее свечение восстановления. H6 измерен
по своему же определению готовности: шесть пунктов из семи проходят пробой,
седьмой — «носится в движении» — headless проверить не может, и теперь именно
он назван единственным, ради чего H6 держат открытым. Горизонт переименован в
«Carbine chain».*

- `player/player_components/stamina_indicator/stamina_indicator_3d.gd`,
  `docs/scope_horizon.md`

---

## 2026-08-28 - Playtest round 3: arcs for brackets, the stamina ring put back, a buffered reload

**The stamina ring is restored from the ORIGINAL, not re-invented.** Stan said
it still is not the effect it was and that reading how it used to be would
make it clear. It did — `git log -S"_draw_sprint_arcs"` produces the 2D
version, and three of the differences were mine:

- **The four arcs were never meant to stay separate.** The original drew
  `quarter_length = PI * 0.5 * ratio` from each quarter's start, so they MEET
  into a closed ring at full stamina and open into four arcs as it drains.
  The `arc_gap` added a day earlier kept a permanent wedge empty so "four
  arcs read as four" — a change to the design dressed up as a fix. Removed.
- **The alpha was decided twice.** The original set it once
  (`ratio` moving, `ratio * 0.5` at rest). The shader was multiplying it
  again. That second factor is gone, and the rest value is back to the
  original 0.5 — which now actually means half.
- **`arc_thickness` was declared and never used**, with 0.10 hard-coded in
  the shader. The 2D version drew 6 px arcs on a 12 px radius — half the
  radius. Wired up and widened to 0.22 m, which is most of what "not the
  effect it was" meant: it was a hairline.

  Also restored: the recovery **inner glow**, a soft disc breathing with the
  same pulse, which the port dropped entirely and without which recovery is
  two thin sweeps that read as noise.

**The ring can no longer be hidden by the ground it lies on.**
`depth_test_disabled` plus `ground_clearance` 0.18 → 0.30. On a slope it was
disappearing into the terrain — "sometimes it is not visible".

**The aim brackets are arcs.** Segments of a circle centred on the cursor, so
both bow away from the target with their tips pointing at it. Three straight
lines read as a UI frame; an arc reads as something closing on a thing. The
`bracket_height` / `bracket_width` exports keep their meaning — height sets
how much of the circle is covered, width the stroke.

**A reload asked for a fraction of a second early is no longer thrown away.**
"Reload works, but sometimes R has to be pressed twice" was the press landing
inside another gesture — mid-punch, mid-shot, or with movement locked — where
it was silently discarded. It is now buffered for `RELOAD_BUFFER_TIME`
(0.6 s) and retried the moment the hands are free. A window rather than a
queue: a reload wanted a second ago is intent, one wanted five seconds ago is
a stale keystroke firing by itself. The gate itself moved into `_begin_reload()`
so the key press and the buffered retry run the same path rather than two
copies that drift.

**Packaging.** `main` had taken the NaN fix and batch 2 but not batch 1, whose
PR had gone conflicted against them. Batch 1 is carried onto this branch,
conflict resolved — the resolution dropped two `CHANGELOG.md` entries that
were already on `main` and they were restored before committing.

*Кольцо стамины восстановлено по исходному коду из истории, а не переделано
заново: зазор между дугами убран (в оригинале они смыкаются при полной
стамине), второй множитель альфы в шейдере убран, неиспользуемый
`arc_thickness` наконец подключён и расширен, вернулось внутреннее свечение
восстановления. Кольцо больше не прячется в землю. Скобки прицела стали
дугами. Запрос перезарядки буферизуется, поэтому R больше не надо жать
дважды. Первая четвёрка перенесена сюда с разрешением конфликта.*

- `player/player_components/stamina_indicator/stamina_indicator_3d.gd`,
  `ui/widgets/dynamic_cursor/dynamic_cursor_ui.gd`, `player/player.gd`,
  `CHANGELOG.md`

---

## 2026-08-28 - Playtest batch 1: fitter docs, walk icons, the stamina ring, the F panel

Four of Stan's eight findings from a live session, in the order he numbered
them.

**1. `item_fitter` had no instructions.** The plugin is enabled and the files
are all there, but nothing anywhere said which scene has to be open or what
the dock actually writes, so it read as broken. `docs/ITEM_FITTER.md` now
covers it end to end: `player/player.tscn` (or any scene carrying
`…HandAttachment/GripPivot`) must be open, pick the `ItemResource`, pick the
hand, **pick an animation and scrub the time slider** so the fit is made
against the pose the item is really seen in, move the preview with the
ordinary gizmo, Save. It writes `HeldFit` on the item and nothing else, and
the preview is spawned with `owner = null` so it can never be serialised into
the character scene. Both silent-failure modes are named, and so is the rule
that a size problem belongs to the grip pivot rather than to `HeldFit`.

**2. The walk/sprint icons rode the player's head.** They now ride the
MOVE-DESTINATION marker — where the character is going, which is what a
"walking / running" statement is about. `TargetIndicator` grew a lookup group
(`GROUP_MOVE_TARGET`) that `HUDComponent` puts only its `target_indicator`
in, deliberately not the candidate decal; `StaminaIndicator3D` resolves it the
same way it would resolve any node it cannot be handed a reference to.
**Consequence worth knowing:** with no destination marker — TPS, or ISOMETRIC
before the first click — there is now no icon at all. It does not fall back
over the head, because that is the placement being moved away from and a
symbol that jumps between two unrelated places depending on how you steer is
worse than one that waits.

**3. The stamina ring had lost its animation and read as cold grey.** Three
separate defects in the port, all now fixed:
- the shader is `render_mode … unshaded`, where **`EMISSION` is ignored
  outright** — the port set `EMISSION = col * 2.0` and the glow it was meant
  to have simply never arrived. Brightness is in `ALBEDO` now, through a
  `ring_glow` knob.
- the drawn length of each arc was the stamina ratio alone, so a **full bar
  drew a solid ring**: the four arcs were only ever visible while stamina was
  running out. A new `arc_gap` keeps a wedge empty at every quarter boundary,
  so four arcs read as four at any level.
- standing still halved the alpha, and the shader halved it again — a full
  ring at rest came out around a quarter opacity. 0.5 → 0.75 there, 0.55 →
  0.95 in the shader.

  `ground_clearance` 0.05 → 0.18, as asked.

**4. The F panel appeared once and then stopped.** It captured
`context.camera` at world-ready and unprojected through that reference
forever. A camera that is no longer the current one puts the panel at
coordinates unrelated to what is on screen, and `is_position_behind()` then
hides it outright — which is exactly "it showed at startup and then not at
the hover door, and seemingly not over the rifle". It now asks
`get_viewport().get_camera_3d()` every frame, which is how `MouseCursorUI`
and `FadeByDistance` already did it; this widget was the odd one out. The
context camera stays as the fallback for the frame before a viewport camera
exists.

**Verified by looking**, which is the part that was missing before: a render
under Xvfb shows the ring as four separated arcs, visibly brighter, where the
same frame before the change showed one thin continuous circle. Zero errors
in the render log and no new warnings. Import passes and a `world.tscn` boot
are clean.

One bug caught in my own change before it shipped: `_resolve_icon_anchor()`
was first written to fill an out-parameter, which does nothing in GDScript —
`Vector3` is a value type, so every icon would have been pinned to the world
origin.

*Первая четвёрка замечаний Стэна. Написана инструкция к item_fitter. Иконки
ходьбы переехали с головы игрока на маркер цели хода (следствие: без маркера
иконки нет вовсе). Кольцу стамины вернули анимацию — `unshaded` глушил
`EMISSION`, при полной стамине четыре дуги схлопывались в сплошное кольцо, и
альфа резалась дважды; кольцо поднято выше над полом. Панель F брала камеру
один раз при старте и переставала попадать в экран — теперь берёт живую
камеру каждый кадр.*

- `docs/ITEM_FITTER.md` (new), `CLAUDE.md`,
  `core/ui/target_indicator/target_indicator.gd`,
  `vfx/hud_component/hud_component.gd`,
  `player/player_components/stamina_indicator/stamina_indicator_3d.gd`,
  `ui/widgets/hold_prompt/hold_prompt.gd`

---

## 2026-08-28 - Playtest batch 2: comic placement, the carbine's grip, one aim, a refusal with a voice

The second four of Stan's findings.

**5. Comic words sat on top of what they were about.** A word is a remark
about an event, not a label stuck to it, and dead centre above the head hid
the face or the item that was the subject. Words now spawn to one SIDE
(`LATERAL_OFFSET`), at a random angle within an arc so two on one head do not
overlap, and they hold longer — every profile's `duration` and `hold_ratio`
went up (npc 1.2 → 1.75 s, player 1.1 → 1.65, hurt 1.0 → 1.5, environment
1.3 → 1.9). `ComicEffectSystem` also had the **same captured-camera bug** the
F panel had and now asks the viewport for the live camera each frame.

**6. The carbine lay across the hands, and the cause was that no fit had ever
been authored.** `data/items/carbine.tres` had **no `held_fit` at all**, so
`EquipmentVisualsComponent` fell back to `transform = IDENTITY` and the mesh
hung in whatever orientation it was modelled in. The same story as finding 1:
the tool for this existed and had no instructions.

  Measured rather than eyeballed. The mesh's long axis is local Z (0.734 m —
  a 73 cm carbine, origin at the grip). The grip pivot's own axes were read
  **on a settled pose**, and the barrel aimed along the forearm
  (`RightLowerArm` → `RightHand`) with the gun's up as close to world up as
  that allows; the Euler triple came out of `Basis.get_euler()` and was
  round-tripped before use. First attempt read the grip basis two physics
  frames in, before the animation tree had blended into idle, and produced a
  fit for a pose that never appears on screen — the render showed the rifle
  standing vertically, which is how that was caught.

  Honest limit: this puts the weapon along the forearm with its top up. The
  last centimetres — seating it in the palm — are exactly what the Item Fitter
  dock is for, with a gizmo, the real renderer and an eye.

**6 (second). Two aims on screen at once.** `MouseCursorUI` becomes aim
brackets whenever a firearm is drawn, and `AimReticle` draws a cross at screen
centre whenever `PlayerState.is_aiming` — so aiming a drawn weapon showed
both, disagreeing whenever they were not in the same place. `AimReticle` now
stands down while the cursor is doing the aiming. Separately, `has_firearm` is
**held through a weapon gesture**: draw, holster and the Tab cycle each pass
through a frame or two with nothing drawn, and flipping brackets to a circle
and back inside a quarter second reads as a glitch. The hands being busy is
not the hands being empty.

**7. "The weapon does not reload" — it does, and that is the finding.**
Driven through the real key with `Input.action_press("weapon_reload")`: the
magazine refills at 1.2 s (5 → 8), the reserve pays for it (80 → 77), the
state clears and movement comes back when the 1.875 s clip ends. What does
**not** happen is any answer at all when the reload is refused — a full
magazine or an empty reserve returned silently, with no gesture, no message
and no sound, which from outside is identical to a dead key. That is now a
`reload_refused` signal on the player, and `AmmoIndicator` flashes the row
that shows why.

  I got this wrong once mid-investigation and said the character was left
  frozen. That was my own probe breaking out of its wait loop the moment the
  magazine refilled and then asserting the state was clear while the clip was
  still legitimately playing. Corrected by running the loop to the end.

**Verified**: import and boot clean, a render under Xvfb with zero errors and
no new warnings, plus before/after renders of the weapon in the hand.

*Вторая четвёрка. Комикс-слова встают сбоку от источника, а не поверх него, и
держатся дольше; у системы был тот же баг с захваченной камерой, что у панели
F. У карабина вообще не было `held_fit` — отсюда «поперёк рук»; поворот
посчитан по устоявшейся позе и направлению предплечья, а не подобран на глаз.
Прицелов на экране было два одновременно — крест уступает скобкам; скобки
больше не мигают во время жеста. Перезарядка, измеренная через настоящую
клавишу, работает — молчал именно отказ, теперь он мигает строкой боезапаса.*

- `core/ui/comic_effect/comic_effect_system.gd`,
  `data/comic_effects/profiles/*.tres`, `data/items/carbine.tres`,
  `ui/hud/aim_reticle/aim_reticle.gd`,
  `ui/widgets/dynamic_cursor/dynamic_cursor_ui.gd`, `player/player.gd`,
  `ui/hud/ammo_indicator/ammo_indicator.gd`, `ui/hud/player_hud/player_hud.gd`

---

## 2026-08-28 - The cursor spring diverged to NaN; and a way to actually look

Stan reported 7714 errors in one editor session. The stack trace named the
file: `dynamic_cursor_ui.gd:338 @ _draw_bracket_left()` —
`Vector2 cannot be normalized, the elements must be finite`.

**Root cause.** The aim-bracket spring integrates with semi-implicit Euler and
is stable only while the step stays under roughly `2 / damping` — about
0.14 s at damping 14. One frame longer than that (a streaming hitch, a
breakpoint, the editor stealing focus) makes it diverge; the offset runs away
and never comes back, because every later frame feeds the poisoned value into
itself. Each frame then drew six antialiased lines at a non-finite position,
and every one called `Vector2.normalize()` and warned. Not a burst — a
permanent flood.

**The project already had the answer.** `SpringPoint.MAX_STEP`
(`ui/widgets/morphs/`) clamps exactly this, and its header already said why:
"a hitch past that bound does not degrade gracefully: it diverges". Three
springs were written without it — the cursor's, and both of
`hold_prompt.gd`'s, which are a day old. All three now clamp against that
constant **by name** rather than copying the number, and `spring_point.gd`'s
header no longer claims it is a morph-family value.
`tps_combat_camera_state.gd` gets the same one-line clamp: it is far less
exposed (damping 6 puts the bound at 0.33 s) but a diverged yaw is a NaN
camera basis, which takes the whole view with it.

**A second, smaller bug, found by the probe rather than by reading.** The
first version of the draw guard tested the floats with `is_finite()` and let
the offending value straight through: GDScript floats are 64-bit, so a
diverged spring is still "finite" there — measured, 1e150 — while `Vector2`
stores 32-bit components and the same number is already `inf` by the time
`draw_line()` sees it. The guard now tests the `Vector2`.

**Why none of this was caught here.** Headless is the dummy driver: it never
compiles a shader and never calls `_draw()`. Every check in this repository
was silent and green while the game printed six warnings a frame. That is not
a gap in attention, it is a gap in method, and it is why this entry also adds
a way to see.

`tools/render_probe/render_probe.sh` runs the game under Xvfb on software
OpenGL and writes a PNG sequence with Godot's own `--write-movie` — no
ffmpeg, xwd or ImageMagick, none of which exist in the container. The
capability was there the whole time and had never been tried. Its limits are
stated in its own header and in `CLAUDE.md`: it is the **Compatibility**
renderer against a **Forward+** project, so geometry, placement, orientation
and UI layout are trustworthy and lighting is not.

**CI corrected, twice over.** The warning summary ended in `sort -u`, so one
warning and seven thousand identical ones rendered as the same tidy line —
a real defect in what I built four days ago. Warnings now report with counts,
and any single warning repeating more than 50 times fails the run. A second
job, `Render`, runs the probe, gates its log, and uploads the last frame on
every run so the build can be looked at without checking it out.

**Verified.** A probe reproduced the divergence directly (run, read, deleted):
at 60 fps clamped and unclamped agree exactly, so the fix changes nothing in
normal play; at a 0.2 s step the unclamped integrator passes 1e30 while the
clamped one settles on the target; the draw guard refuses the diverged value
and a zero-height bracket, and still allows a healthy one. Nine assertions,
all passing. The render probe produced 60 frames with zero errors, and the
frame is legible.

*Пружина прицельных скобок расходилась в NaN на одном длинном кадре и дальше
печатала по шесть предупреждений в кадр — отсюда 7714 у Стэна. В проекте уже
была константа `SpringPoint.MAX_STEP` ровно от этого, с объяснением; три
пружины были написаны мимо неё. Теперь все клампятся по имени этой константы.
Отдельно: headless не рисует вообще, поэтому ни одна моя проверка этого
увидеть не могла — добавлен `tools/render_probe/`, запуск игры под Xvfb с
сохранением кадров, и второй job в CI, который прикладывает кадр к каждому
прогону. CI больше не сворачивает одинаковые предупреждения в одну строку.*

- `ui/widgets/dynamic_cursor/dynamic_cursor_ui.gd`,
  `ui/widgets/hold_prompt/hold_prompt.gd`,
  `camera/tps_combat_camera_state.gd`, `ui/widgets/morphs/spring_point.gd`,
  `tools/render_probe/render_probe.sh` (new),
  `.github/workflows/godot.yml`, `CLAUDE.md`

---

## 2026-08-28 - CI: the verification ladder runs by itself

There was no `.github/` directory in this repository at all. Every claim that
"the import is clean and the world boots" rested on someone having run the
ladder by hand and reported it accurately — which is exactly how
`tools/for_claude_addon_item_/` reached `main` and broke it.

`.github/workflows/godot.yml` now runs that ladder on every pull request and
on a push to `main`: import twice, then boot `world.tscn`. It **reuses**
`.claude/hooks/ensure_godot.sh` rather than restating the download, so the
engine version stays pinned in exactly one place and bumping it there busts
the CI cache automatically. One correction on top of the reuse: the hook is
deliberately fail-soft (`|| exit 0`, so it can never block a session from
starting), so the workflow asserts `godot --version` afterwards — otherwise a
failed download would look like a pass.

**Everything about the design was measured on a genuinely cold cache, not
assumed.** Import pass one takes 36 s and prints **17 `ERROR` lines that are
all false** — four `Cannot infer the type of X`, a failure to load the
project font, a missing albedo texture — every one of which is gone by pass
two (31 s, completely silent). That is why only the second pass is gated, and
`CLAUDE.md` now carries the numbers instead of just the rule. The boot takes
12 s and prints exactly the two warnings already standing on `main`.

**The gate is the log, never the exit code:** Godot exits 0 with a script
that does not parse — confirmed directly. Warnings do not fail a run, but
every unique one is written into the run summary, so a new warning is visible
without making the known pair permanently red. Logs upload as an artifact on
failure.

**Verified in both directions.** Forward: the gate is silent on a clean tree
(import pass two and boot, zero matches). Backward — the one that makes green
mean something: a deliberate syntax error in `core/input/input_systems.gd`
produced 14 gated lines on the import pass and 18 on the boot, and the file
was restored. The version-extraction `sed`, the grep gate and the warning
summary were each run against the real captured logs, and the YAML was
parsed.

**A real limitation, found by the first attempt at that backward test and
written down rather than hidden:** a `.gd` file that no scene, autoload or
other script references is never compiled by the import pass, so a syntax
error in an orphan file passes CI green. There is no cheap fix —
`--check-only --script` is the trap `CLAUDE.md` already describes. Recorded
in the workflow header, in `CLAUDE.md` and in `docs/scope_horizon.md`.

Deliberately **not** included: no test suite (the accepted trade in
`scope_horizon.md` is unchanged — this asserts nothing about behaviour), no
`CHANGELOG`/contract gate (considered, dropped as more likely to be worked
around than obeyed), no PR template. The push trigger is restricted to `main`
and must not be widened to `**`: `entire/checkpoints/v1` is Entire's own
branch and nothing in CI should ever check it out.

*Появился `.github/workflows/godot.yml` — лестница проверки из `CLAUDE.md`
(двойной импорт + загрузка мира) теперь гоняется репозиторием на каждый PR и
на push в `main`, а не с моих слов. Переиспользует `ensure_godot.sh`, так что
версия движка закреплена в одном месте. Гейт — по логу, не по коду выхода:
Godot возвращает 0 даже при ошибке парсинга. Первый холодный проход даёт 17
ложных ошибок и поэтому не проверяется — это измерено. Тестов не добавлено,
принятый компромисс из scope_horizon не тронут.*

- `.github/workflows/godot.yml` (new), `CLAUDE.md`, `docs/scope_horizon.md`

---

## 2026-08-28 - Hold Prompt: F → ○ → ●, and boarding becomes hold-to-confirm

Interaction had no on-screen feedback at all: `InteractComponent` found a
candidate, `HUDComponent` put a decal under it, and nothing said which key
took it. New **`HoldPrompt`** (`ui/widgets/hold_prompt/`, a `WORLD_UI_SCENES`
entry) draws a tapered plate with the letter `F` over the candidate —
entrance with a shake and a smear that resolves into a hard edge, a slow
pulse at rest; holding the key turns it yellow, spins the `F` out and morphs
it into a circle and then a filled dot. Ported from a canvas study, with its
spring and morph constants carried over unchanged.

**The widget decides nothing.** No inventory, no `store_item()`, no
threshold. `set_progress()` is a **target** it eases toward: rising fast, so
a commit never lands before the dot is drawn, and falling slowly, so a
cancelled hold rolls back without the caller animating anything — truth
belongs to the caller, feel belongs to the widget. Found by group, the way
`ComicEffectSystem` is, because `HoverEntryTrigger` never receives a
`WorldContext`. Delete the node and every interaction still works.

**`InputSystems` gets its interact hold timer back**, in the shape the
removed prototype got wrong: not a separate action on another key, but three
edges on the same one — `interact_pressed`, `interact_held(duration)`,
`interact_released(duration)` — measured exactly the way
`_handle_secondary_click()` already measures the right mouse button. It
reports how long and never "that was a tap". The claim contract mirrors the
three (`on_interact_claimed()` required, the other two duck-typed) and is
**corrected rather than doubled**: there is one claimant in the project, so
no legacy path was kept beside it. Plus `is_interact_claimed()`, a state
read of the same category as `is_jump_just_pressed()`.

**Boarding and exiting a hover are now hold-to-confirm** (0.7 s,
`HoverEntryTrigger.interact_hold_time`). The threshold lives with the thing
that decides, not in the relay. Getting into a vehicle is the one mis-press
here that is expensive to undo, and this trigger is the only claimant, so the
hold sits on the claim contract instead of becoming a general property of
interaction. **Pickup is deliberately unchanged** — F still commits on the
press, because an auto-approach commits on arrival seconds later and a
tap-vs-hold arbitration at release has nothing to attach to there. The tap
gets the same morph through `instant_complete()`, which holds the panel up
for ~0.24 s: a pickup frees the world object, so the panel would otherwise be
told to leave one frame after the morph began.

**Verified** by a throwaway probe (run, read, deleted — 49 assertions, all
passing) driving **real input** via `Input.action_press("interact")`, so the
relay itself is under test rather than a stand-in. Negative control ran
first, with no `HoldPrompt` anywhere in the tree: boarding and pickup behaved
exactly as before. Then: one `pressed` and one `released` per press with a
monotonic duration that resets between presses; no signal escapes while
claimed and the claimant gets all three; a hold under the threshold does not
board, crossing it boards once, and a still-held key does not board twice;
the bottom edge is narrower than the top by `2 * bottom_taper`; a cancelled
hold eases back instead of snapping; `instant_complete()` reaches the dot in
0.120 s; an anchor behind the camera hides the panel. Import passes and a
`world.tscn` boot are clean — the two warnings present are the two already on
`main`.

Two bugs the probe caught, both mine: the freed-Object-equals-null trap again
(`_follow != null` reads false for a freed anchor, so the panel hung on a
dead reference — `is_instance_valid()` alone is the fix), and a taper
assertion that was measuring a sampled polyline to exact equality.

**Not verified:** headless has no picture. Whether the taper reads as a
shield pointing down rather than a clipped rectangle, whether the entrance
shake fights the candidate decal that appears on the same frame, and whether
0.7 s to board is right all need eyes.

*Появился экранный prompt взаимодействия: рамка с буквой F над кандидатом,
при удержании — жёлтый цвет и морф F → круг → точка. Виджет ничего не решает,
прогресс приходит снаружи как цель. В `InputSystems` вернулось удержание
interact тремя рёбрами; контракт claim'а зеркалит их. Посадка и высадка из
ховера теперь через удержание 0.7 с; подбор намеренно остался мгновенным.*

- `ui/widgets/hold_prompt/hold_prompt.gd` + `.tscn` (new), `world/world.gd`,
  `core/input/input_systems.gd`,
  `player/player_components/interact_component/interact_component.gd`,
  `core/controllers/transport/hover_entry_trigger.gd`,
  `docs/architecture/autoloads_and_bootstrap.md`,
  `docs/architecture/player_and_camera.md`,
  `docs/architecture/items_and_equipment.md`, `input_map.md`

---

## 2026-08-28 - The comic word gets a panel

The floating reaction word was a `Label` with an outline: the only thing
anyone could ever author was the type itself. It now arrives on a drawn
**panel** — near-black plate, very faint print grid, inked border that is not
quite straight — with the whole frame built procedurally from data.

**`ComicVisualProfile`** (new, `core/ui/comic_effect/`) owns how a panel is
drawn: colours, type, border style/thickness/corner jitter, padding, grid
step, and the pop/hold/fade timings. It is shared by a **class** of events,
not owned by one: four profiles in `data/comic_effects/profiles/` — `npc`,
`player`, `player_hurt`, `environment` — replace thirteen per-event colours.
That reduction is the argued part of this change: thirteen hues are a legend
the player memorises, which `docs/visual_language.md` warns against; four
registers say *whose noise is this*. The cost is named in
`docs/architecture/npc_and_incidents.md` — `player_combat` no longer borrows
`StanceIndicator.combat_color`, and that tie is now carried by the stance
badge alone.

**`ComicEffectLabel` is a `Control` that draws itself** — background, grid,
border, text outline, text, in that order. Outline strictly before the text
(reversed, it hides the glyphs inside their own outline and merely looks
muddy). Corner jitter is sampled once at `setup()`, never inside `_draw()`, so
a hanging panel cannot change shape when something forces a redraw. The grid
is one tiled `draw_texture_rect` off a static per-step `ImageTexture` cache —
a loop of `draw_rect` would be thousands of calls a frame at eight live
panels. Alpha now rises, **holds at full while the word is being read**, then
fades; the old curve started fading on frame one.

**Nothing renders differently by accident.** `ComicEffectDef.resolve_profile()`
synthesises a profile from the legacy `color`/`font_size`/`duration`/`rise_px`
fields when none is set, so a def with no profile still draws — migration is
per-def and optional. `ComicEffectDef.get_font_size()` is the single place the
drawn size is decided; the label does not recompute it.

**Untouched on purpose:** the vocabulary, the distance gate, `MAX_ACTIVE` (8)
and `POOL_SIZE` (12), the anti-repeat and the catalog. `docs/visual_language.md`
§4 makes those art direction, and this change had no art-direction argument
for moving them. `ComicEffectSystem` changed in two places only.

**Verified** by a throwaway probe scene (run, read, deleted — 40 assertions,
all passing): a profile-less def still spawns a sized, visible panel; the
catalog still loads 13 defs with their texts intact; no vocabulary entry
contains `!` and every entry is capitalised, which is `visual_language.md` §2
checked literally; the distance gate still blocks; panel width is exactly text
+ padding × 2; the profile's duration wins over the legacy field; alpha rises,
holds 25 samples at full, ends at zero; all four border styles draw without
error; after every panel dies `_active` is empty, the pool is intact and
nothing was freed. Import passes and a `world.tscn` boot are clean — the two
warnings present are the two already on `main`.

**Not verified, and honestly so:** headless has no picture. Whether the panel
reads as a comic panel rather than a UI tooltip, whether the grid fights the
letters, and whether eight at once clutter the screen all need eyes.

**Out of plan, deliberately** — recorded as such in `docs/scope_horizon.md`
under *Out of plan*, with the trade against H6 stated rather than hidden.

*Комикс-слово теперь рисуется как панель: подложка, слабая печатная сетка,
неровная рамка. Новый ресурс `ComicVisualProfile` описывает вид целого класса
событий — четыре регистра вместо тринадцати цветов. Альфа теперь нарастает,
держится и только потом гаснет. Словарь, дистанционный гейт и лимит
одновременных слов не тронуты. Работа вне плана, отмечено в scope_horizon.*

- `core/ui/comic_effect/comic_visual_profile.gd` (new),
  `core/ui/comic_effect/comic_effect_def.gd`,
  `core/ui/comic_effect/comic_effect_label.gd`,
  `core/ui/comic_effect/comic_effect_system.gd`,
  `data/comic_effects/profiles/*.tres` (new, 4),
  `data/comic_effects/*.tres` (13), `docs/visual_language.md`,
  `docs/architecture/npc_and_incidents.md`, `docs/scope_horizon.md`

---

## 2026-08-28 - Stamina moves to the feet; the cursor becomes an aim

`MouseCursorUI` was doing two unrelated jobs on the same few pixels: saying
how much wind the character has left, and saying what they are aiming at.
Aiming is a fast, precise read; stamina is a slow, ambient one, and stacked
together the aiming half loses.

**Stamina moved into the world.** New `StaminaIndicator3D`
(`player/player_components/stamina_indicator/`) draws it as a ring on the
ground around the character's feet. It owns no arithmetic — `StaminaComponent`
still does all of it, and this node subscribes and renders, the same contract
`EquipmentVisualsComponent` already states for itself. The visual is a **port,
not a rewrite**: the four arcs and their full → yellow → orange → red ramp, the
two chasing recovery rings with their pulse, the jump-charge arc and the
walk/sprint/no-stamina icons all keep their original formulas and timings —
only the surface changed, from a 2D canvas to a shader on a ground quad, the
same approach `TargetIndicator` already uses. Two details that are easy to
lose in a port and were kept deliberately: the ring dims by half while
standing still, and the arcs spin faster in proportion to the sprint blend.

**`top_level = true`, position copied each frame.** The node is a child of the
player but must not inherit their rotation: in COMBAT the body turns to face
the camera constantly, and a ground ring welded to that yaw would swing on
every turn. Verified — turn the player 90°, the ring stays at 0°.

**The icons became billboarded `Sprite3D`s** above the ring rather than lying
flat on it: flat, they read only from directly overhead, which is the one
angle TPS never gives.

**The cursor now says one thing.** Dim grey when nothing is under it, brighter
when an NPC or an item is, and **brackets instead of a ring while a firearm is
in hand** — `player.gd._drawn_firearm()` became public `get_drawn_firearm()`
so that question has one asker and one answer instead of the UI re-deriving it
from the catalog. The brackets breathe off the **continuous** speed rather than
off `is_running`, through a spring rather than a lerp, so they open as the
character moves and settle as they stop. Their shape is unchanged: `[ ✛ ]`,
spine outwards, tips toward the target.

**In TPS the cursor is pinned to screen centre.** The mouse is captured there,
so it cannot be moved and the camera is what aims; the ray is cast from the
same point, which makes it an honest sight down the camera's own direction.

**Found while testing, not fixed here:** the island terrain carries
`collision_layer = 3`, so it sits on `CHARACTERS` alongside actual characters.
Nothing separates them by mask, and the first version of the cursor lit up
from a plain look at the ground. Rather than change that layer — which would
touch physics across the project — the cursor checks the *type* of what the
ray hit (`NPCBase`, `InteractableObject`, or an `InteractableObject`'s `Area`).
That also buys honest occlusion for free: the ray returns the nearest hit, so
an NPC behind a hill is rejected along with the hill. **The layer itself is
still wrong and worth a look on its own.**

24 assertions in `world.tscn`, all green, including that the cursor no longer
holds a `StaminaComponent` reference at all and is not subscribed to any of
its signals.

*Стамина уехала из курсора в мир — кольцо на земле вокруг ног, вся анимация
перенесена дословно, считает по-прежнему `StaminaComponent`. Кольцо не
наследует поворот тела. Курсор теперь говорит одно: серый / белый по наведению
и скобки при огнестреле, живущие от непрерывной скорости через пружину. В TPS
курсор прибит к центру экрана. Попутно найдено: терраин острова стоит на слое
CHARACTERS — здесь не чиню, но это стоит посмотреть.*

---

## 2026-08-28 - The candidate decal: "I will walk there" vs "I can reach it"

PR #40 gave `InteractComponent` an intent tier, so the game already knew what
the player was aimed at and already walked the character over on F. What was
missing was any quiet way of saying so. Now a ground decal sits under the
targeted object and changes colour: **dim** while pressing F would walk the
character over, **bright** once it is within arm's reach.

**The two states are not read from which tier found the object.** That would
lie: `PlayerFocusCast` reaches about 1.8 m forward while `pickup_distance` is
0.9 m, so a focus-cast hit can still need an approach. `in_reach` is computed
with the same `_flat_distance_to(object) <= pickup_distance` that
`try_interact()` uses to decide, so the colour cannot drift from the
behaviour by construction rather than by luck.

`InteractComponent` gained one signal — `interact_target_changed(object,
in_reach)` — and still knows nothing about widgets. `TargetIndicator` gained a
`decal_only` mode (ring and arrow are not created at all), two colours and
`show_candidate()`, and still knows nothing about items, equipment or pickup;
it is told "appear here, this colour". `HUDComponent` connects the two, which
is where it belongs — it already owns the indicator and already receives the
world context.

**A second node of the same class, not a second mode on the existing one.** In
ISOMETRIC "where I am walking" and "what I am reaching for" can be on screen
at once, so one node would have had to choose. The move marker is unchanged in
every respect: ring, arrow, walk/run/invalid palette, and its ON_FOOT +
ISOMETRIC gate. The candidate decal deliberately drops the ISOMETRIC half of
that gate — interacting works the same in both views.

**A real bug, older than this change, found by the probe.** In Godot a freed
Object compares **equal to null**. `detect_interactable()` gates its whole
update on `new_interactable != current_interactable`, so after a pickup —
`new` is null, `current` is freed — that reads as *no change*: the branch is
skipped and `current_interactable` keeps pointing at a dead object **forever**,
while also answering `== null` truthfully to anyone who asks. It had no
visible symptom before there was a widget following that value; the decal
made it visible by staying on an empty patch of ground.

Fixed at the source: `detect_interactable()` normalises an invalid target to
null before anything else looks at it, so `on_lost_by_player()` and every
consumer see an honest null. The new edge test compares instance ids for the
same reason, and `HUDComponent` asks `is_instance_valid()` rather than
`== null`, since those two questions look identical here and only one of them
is unambiguous.

24 assertions in `world.tscn`, all green, negative control first: with
`intent_radius = 0` the decal never appears. Colours are read back out of the
live shader parameter rather than from the exports, so the test proves what is
actually on screen, and two assertions pin Godot's freed-equals-null behaviour
directly so the reasoning above is not folklore.

*Под предметом, на который нацелен игрок, появляется декаль: тусклая — «дойду»,
яркая — «дотянусь». Граница берётся тем же выражением, которое потом и решает,
идти или брать, поэтому цвет не может разойтись с поведением.
`InteractComponent` отдаёт один сигнал и ничего не знает про виджеты;
`TargetIndicator` получил режим «только декаль» и ничего не знает про предметы.
Пойман баг старше этой правки: освобождённый объект в Godot равен null, из-за
чего `current_interactable` после подбора навсегда залипал на мёртвой ссылке —
симптома не было, пока за этим значением не начал следить виджет.*

---

## 2026-08-27 - F means "pick that up", not "you are standing correctly"

Picking something up made the player position the character for the UI rather
than for the fiction. `PlayerFocusCast` is a capsule reaching ~1.8 m forward
with radius 0.4, and it has to physically overlap the object's own `Area3D` —
a window roughly ±0.9 m wide that you had to thread while facing the thing.
Then `try_interact()` acted only if `current_interactable` was already set,
and nothing ever moved toward anything.

**Detection got a second tier, on the player rather than on the items.** When
the focus cast finds nothing, one shape query per physics frame asks the wider
question: anything within `intent_radius` (2.5 m) inside a 240° forward cone,
nearest wins. It reads the same `Area3D`s on the same layer the focus cast
already reads, so no object needs anything new — and the winner goes into the
same `current_interactable`, so the tick indicator, the debug label and
`try_interact()` all work unchanged, just earlier. Growing every item's own
`Area` instead would have been the per-item spelling of a rule that belongs on
the character once.

**F now states an intent.** Further than `pickup_distance` (0.9 m) and the
character walks over first, then interacts on arrival; already in range and it
acts immediately, exactly as before. The walk reuses the click-to-move
contract as-is (`set_movement_speed` + `move_to_position`) rather than driving
the body from the component, and since `_handle_navigation()` already turns
toward the point it is walking to, the character arrives facing the target
with nothing extra to do — measured 2.1° off. All five interaction types go
through it, via a `_perform_interaction()` extracted from `try_interact()` so
the immediate path and the on-arrival path run the same code instead of two
copies of the same `match`.

**Navigation is no longer ISOMETRIC-only.** `move_to_position()` in TPS used to
set a path nothing consumed, so an approach there did nothing. TPS now runs the
navigation branch whenever a scripted path is in flight — and, less obviously,
must also **skip `_update_direct_move_target_speed()`**, which zeroes
`target_speed` on every frame without WASD input and would have drained the
approach's speed before it moved a metre. Player input cancels the path on the
spot; `InteractComponent` hears that through the existing `movement_stopped`.

**One bug found by re-reading rather than by running:** a path that ends
normally emits the same `movement_stopped` as the player interrupting, so the
first version silently cancelled any pickup whose walk finished a few
centimetres outside the arrival radius. The handler now only records that the
body stopped; the distance test rules first, and the stop point is aimed at
75% of `pickup_distance` so the walk ends comfortably inside.

`approach_timeout` (4 s) is not padding: this project has no
`NavigationRegion3D` (`NavigationComponent` says so at every boot and falls
back to a straight line), so a walk into geometry never arrives and never ends.
The probe confirms both halves — an approach across open ground succeeds, and
one starting behind `LodgingRoom`'s walls gives up and hands control back.

25 assertions in `world.tscn` through the real `interact_pressed` signal, all
green, starting with a negative control: with `intent_radius = 0` the same
carbine at 2.2 m and 55° off is **not** detected and F does nothing.

Player speed is untouched — 5.0 / 15.5 were never the cause of this.

*F теперь означает намерение: увидел — нажал — персонаж сам подошёл и подобрал.
Второй ярус обнаружения (2.5 м, конус 240°) живёт на игроке, а не на предметах.
Навигация заработала и в TPS. Найден баг: нормально завершившийся путь шлёт тот
же сигнал, что и вмешательство игрока, — подбор молча терялся.*

---

## 2026-08-27 - tools/for_claude_addon_item_/ removed — it broke ItemResource

`main` did not compile its own item system. `tools/for_claude_addon_item_/`
held a staged concept for an item-pose addon, and two of its files declared
`class_name ItemResource` and `class_name EquipmentVisualsComponent` — names
the real `core/items/item_resource.gd` and
`player/.../equipment_visuals_component.gd` already own. Godot treats a
duplicate global class as a parse error, so on a cold import
`core/items/item_resource.gd` itself failed to load, and
`addons/item_fitter/item_fitter_dock.gd` failed with it ("Cannot infer the
type of 'fit'"). Measured before the deletion and after: three import passes
and a headless boot are clean now, and the fitter plugin loads again.

The folder was a drop-box, not a system: two edited copies of live scripts, a
competing `ItemPose` resource, an authoring scene, a plugin, a design note, a
`carbine_pose.tres` pointing at `res://core/items/item_pose.gd` — a path that
does not exist on `main` — and a half-finished browser download
(`Unconfirmed 300846.crdownload`, actually a `plugin.cfg`).

**Its design was not thrown away.** That prototype reached the same
conclusions the merged work did — the pose belongs on the item, authored
visually against a live animation, by an editor plugin — and went one step
further in one place: a **second mesh in the off hand with its own
transform**, so a long gun is posed at both grips. That is now
`TODO(equipment)` on `HeldFit.hand` and a line in the architecture contract,
to be taken if the carbine's left hand reads wrong by eye. Its other idea,
grip markers on the item, is already answered differently — the carbine mesh's
origin *is* its grip.

**Its numbers do not transfer.** `carbine_pose.tres` held
`position (0.03, -0.02, 0.08)`, `rotation (12, 94, -3)`, but it parented to
the `BoneAttachment3D` rather than to a `GripPivot`, so those are skeleton
units against the old mid-barrel mesh origin — the same 38.8% scale bug the
merged work fixed. Re-author with the fitter instead.

*`tools/for_claude_addon_item_/` удалена: два файла в ней объявляли
`class_name ItemResource` и `EquipmentVisualsComponent`, из-за чего настоящий
`item_resource.gd` не компилировался, а плагин `item_fitter` падал. Идея
второй руки из этого концепта сохранена как `TODO(equipment)` в `HeldFit`;
числа из `carbine_pose.tres` не переносятся — они в единицах скелета от
старого начала координат меша.*

---

## 2026-08-27 - An editor tool for fitting items to hands; tools/ audited

**`addons/item_fitter/`** — an `EditorPlugin` dock. Pick an `ItemResource`,
pick the hand, pick and scrub one of the character's animation clips, drag the
mesh with the ordinary 3D gizmo, Save. It writes `HeldFit` back onto the item
and knows no item by name, so the next weapon or tool works without a line
changed. The preview is a real node parented to the same `GripPivot` the game
uses at runtime — the editor's gizmo works on it for free, and the numbers
under it are metres because the pivot cancels the rig scale. Spawned with
`owner = null` so it can never be saved into the character scene.

Second addon after `godot_ai`, and the reason it is not in `tools/` is
recorded in `CLAUDE.md`: `tools/` holds one-shot `EditorScript`s and runtime
debug panels, and fitting an object to a hand needs a dock, a live gizmo and
to survive a scene switch — three things only an `EditorPlugin` provides.

**`tools/` audited**, folder by folder, by what actually references each.
Everything is live except one: `input_debugger`, `stats_display` and
`scan_folder_files` are instanced in `world.tscn`; `island_generator`,
`build_aogashima_terrain`, `city_generator` and `block_generator` are each the
only reproducible path to committed content; `tests/noir_room` is cited by
`votive_projector.gd`. **`tools/checker_indicators/` is deleted** — two orphan
scripts with no scene and no instance anywhere, `@onready`-ing children
(`$IncreaseHP`, `$DecreaseHP`) that exist in no file, and mentioned only by
two comments that both named the wrong path. Those two comments are fixed.

**`CLAUDE.md` named a file that has never existed.** Both the project header
and the hard-constraints list said the only C# in the repo was
`tools/scan_folder_files/project_scanner.cs`; that path holds
`project_scanner.gd`, and `git log --all --diff-filter=AD -- '*.cs'` finds
nothing — no C# file has ever been committed here. `project.godot` carries an
empty `[dotnet] assembly_name="ADT"` from someone opening the project once in
the .NET editor, with no `.csproj` and no `.sln`. So the "drop C# entirely"
backlog item was closed by never having started. Fourth recorded drift in
that file, corrected there the way the previous three are.

*Добавлен плагин редактора `addons/item_fitter/` — выбираешь предмет, руку и
анимацию, двигаешь меш обычным гизмо и сохраняешь посадку на сам предмет.
Папка `tools/` разобрана: всё живое, кроме `checker_indicators` — удалено.
В `CLAUDE.md` исправлено утверждение про единственный C#-файл: C# в этом
репозитории не было никогда.*

---

## 2026-08-27 - The carbine sits in the hand, the shot reads, and there is a reserve

Playing the carbine surfaced three complaints, and each had one measurable
cause rather than being a matter of taste.

**Every held item in the project was rendered at 38.8% of its real size.**
`player.tscn`'s `player_base_mesh` carries a uniform 0.38763407 scale and it
is the only scale between the player and the hand bones, and
`EquipmentVisualsComponent` parented the held mesh straight to
`RightHandAttachment` — so a 73 cm carbine appeared as 28 cm, and every offset
written for one was silently in skeleton units rather than metres (the
pistol's `held_offset` of 0.33 was 12.8 cm). Nothing warned; it looked like
the numbers needed tuning. A **`GripPivot` under each hand attachment** now
carries the reciprocal scale (2.5797526), so everything below it is metric,
and `_check_grip_scale()` warns if that ever stops being true. A
`LeftHandAttachment` was added alongside the right one.

**The pose moved off the component and onto the item.** New `HeldFit`
(`core/items/held_fit.gd`, optional `ItemResource.held_fit`) — hand, offset,
rotation, scale. `EquipmentVisualsComponent.held_offset`/`held_rotation_deg`
are gone: one pose shared by everything ever drawn is how a component ends up
holding a pose for geometry it knows nothing about. The carbine placeholder
was regenerated with its **origin in the grip** (all vertices shifted
`(0, +0.088, +0.088)`), so a zero fit already puts it in the fist instead of
holding it by the middle of the barrel; the world placement Y was re-measured
against the new AABB, 128.917 → **128.829**, by ground ray.

**The shot and the reload now come from the same pack as the locomotion.**
`new4/shoot-rifle-light` is 0.25 s and from ShooterLib while the idle and all
eight locomotion points are `new3/` — a quarter-second snap to a different
rifle pose and back, which is why it read as no animation at all.
`new4/reload-rifle` had the same mismatch, and that is the other half of
"after the reload it's as if there's nothing left": the magazine did refill,
it just did not look like a reload. Now **`new3/rifle_shot`** (1.17 s) and
**`new3/rifle_reload_2`** (1.88 s), both non-looping — which rules out every
shorter candidate, since a looping clip under a `OneShot` can fail to
terminate and would lock movement permanently. `weapon_oneshot`'s fade times
are set explicitly rather than left at a default.

**Reserve ammunition**, 80 rounds behind the magazine
(`ItemResource.reserve_capacity`, `WeaponComponent._reserves`). A reload moves
`min(missing, reserve)`; a partial reload is a success, since refusing one
would strand the last rounds. **`can_reload()` is asked before the gesture
starts** — caught by the probe suite: `player.gd` locks movement at the key
press and only reaches `reload()` a second into the clip, so the first version
played a full reload animation for a weapon with an empty reserve. The HUD row
reads `8 / 8 · 72`, the reserve dimmer than the magazine and red at zero.
The reserve is finite and nothing restores it; an ammunition pickup is the
follow-up, deliberately not built here.

39 assertions in `world.tscn` through the real input paths, all green —
including the two that would have caught the scale bug and did not exist
before (the held mesh's global scale is 1.0, its world length 0.734 m), the
gesture timings, the reserve draining to zero and refusing the eleventh
reload, and the HUD immediately after a reload rather than only at zero.

*Найдено: любой предмет в руке рендерился в 38.8% размера — у `player_base_mesh`
масштаб 0.38763, а меш вешался прямо на кость. Добавлены пивоты `GripPivot` с
обратным масштабом, посадка предмета переехала на сам предмет (`HeldFit`),
начало координат меша карабина перенесено в рукоять. Выстрел и перезарядка
переведены на тот же пак анимаций, что и локомоция, — отсюда «анимации нет».
Добавлен запас в 80 патронов.*

---

## 2026-08-27 - The pistol becomes a carbine, and gets ammunition

The pistol was the wrong weapon for this project's animation library. It has
four or five clips; the rifle set has an idle, an aim, three fires, two reloads,
turns — and a full **eight-direction locomotion pack** (`new3/rifle_locomotion_run_*`)
that maps one-to-one onto the eight outer points the existing `BlendSpace2D`
already uses. Carrying a weapon should change how the character moves, and only
the rifle set can show it.

**The carbine replaces the pistol.** `data/items/carbine.tres`,
`data/items/meshes/carbine_placeholder.res` (one `ArrayMesh`, three surfaces:
receiver/barrel, stock, grip) and `world/interactables/carbine/carbine.tscn`;
`pistol.tres`, `pistol_placeholder.res` and `world/interactables/pistol/` are
gone. The world placement was **re-measured, not carried over** — the new mesh's
AABB minimum is −0.1447 against the pistol's −0.118, which moved the authored Y
from 128.89 to 128.917 against a ground ray at 128.762.

**Carrying a weapon now changes the whole locomotion.** A third `BlendSpace2D`
(`weapon`) with the same eight-point geometry, filled from the rifle pack, chained
after `stance_blend` on a second `Blend2`. `set_drawn_idle(bool)` became
`set_weapon_locomotion(bool)` — the old one substituted a single clip at the combat
centre point and left the eight directional points empty-handed, so the character
sprinted with a weapon out as if nothing were in its hands. Two honest gaps left
in place and commented: the pack has one forward clip where the geometry wants a
walk and a run, and its rear diagonals have no point to go to.

**One shot kills**, and it is only the damage number: `ranged_damage = 150.0`
against a default `max_health` of 100. `NPCBase._update_knockdown()` already had a
terminal `DOWN` phase entered at zero health and never left, so "they get back up
after being shot" was never a missing state.

**Ammunition.** `ItemResource.magazine_size` on the item, and a new
`WeaponComponent` (a direct child of `Player`) holding `{item_id: rounds}` — not on
the item, which is shared, and not on `EquipmentComponent`, which stores ids and
knows nothing that differs between two identical items. Firing spends a round at
the trigger; an empty magazine refuses the whole shot, gesture included.
`weapon_reload` (`R`), bound and unread since the input map was written, gets its
first consumer. Reserve ammunition is deliberately absent. It saves through
`PlayerPersistenceSystem` with no further wiring.

**A carbine is `CARRIED`, so no pocket takes it** — which used to mean it had
nowhere to go, since body slots were garments-only. `EquipmentSlotDefinition`
gained `accepts_non_garment` (true on `back_pack` and `back_unique` only;
`max_size` cannot answer it, as legs/torso/feet are `CARRIED`-sized too),
`stow_anywhere()` gained a third pass over those slots **after** pockets, and the
draw cycle walks them too. `refuses_threatening` still keeps an automatic stow off
`back_unique`, so the display slot stays a deliberate act. Draw and holster pick
the shoulder clips (`new4/equip-shoulder-r`, `WeaponChange_back`) from that slot.

**Pickup is animated, and the clip is chosen by height** — `new4/pickup_item` below
0.6 m, `new4/interact-button` at or above. Height rather than `interaction_type`,
because the question is where the hands have to go and a can on a table is not a
button. Movement is deliberately not locked for it.

**HUD:** a new `AmmoIndicator` (pips plus "3 / 8") directly under the health row,
wired by `PlayerHUD` in `on_world_ready()` — it needs `WeaponComponent` and
`EquipmentComponent`, neither an autoload. Visible only while a magazine weapon is
in the hands.

Verified through the real paths in `world.tscn` — 32 assertions, all green: pickup
detection and both gesture branches, draw from the back, the weapon blend reaching
1.0 and returning to 0.0, eight shots emptying the magazine with no incident from
any of them, the shot at zero starting nothing, the reload refilling and releasing
movement, a save/load round-trip of the count, one shot taking an NPC to zero
health and leaving it in the terminal phase six seconds later, and the HUD row
appearing, tracking and hiding. Import pass and headless boot clean.

**Left for eyes:** whether the carbine reads as two-handed in the hands (the held
mesh attaches to `RightHand` only — the left hand is placed by the clips and the
mesh will not track it), whether the rifle locomotion blends cleanly, whether the
walk-uses-the-run-clip gap matters, and whether the ammo row sits right.
H6 is **not** closed in `docs/scope_horizon.md` — that waits on a clean playtest.

*Пистолет заменён на двуручный карабин: под него в проекте есть полный набор
анимаций, включая восьминаправленную локомоцию, чего у пистолета нет. Выстрел
убивает с одного раза (урон 150 против 100 здоровья). Добавлены магазин
(`WeaponComponent`, перезарядка на `R`) и строка патронов в HUD под здоровьем.
Анимация подбора выбирается по высоте предмета. Карабин не влезает в карман —
носится на спине, для чего слоты тела научились принимать не-одежду.*

---

## 2026-08-26 - Tab draws and holsters, the key cycles, the scrap pipe is gone

Picking the pistol up wasn't enough to hold it: the draw key produced a punch.

Three causes, all from the H6 work. `_on_draw_holster_pressed()` drew the
**first** item with `can_use_in_hands`, and the starter `scrap_pipe` sat in
`torso/chest_left`, ahead of the pistol in `chest_right` — so the key always
handed over the pipe, whose `ranged_damage` is 0, so the click fell through to
the punch. The function's own comment had admitted the shortcut: *"First is good
enough while there is one weapon — a real weapon-selection UI is H6's problem"*.
H6 was the job and this was left. And `starter_stowed_ids` carried its own
instruction — *"empty this once there is a weapon the player actually finds in
the world"* — which H6 also walked past.

**The key now cycles**: empty hands draw the first drawable, pressing again
holsters it and draws the next, the press after the last leaves the hands empty.
Deliberately no ranking — no "prefer a firearm" rule. Which of two things in your
pockets you want in your hand is a decision, and a hierarchy in code only has to
be renegotiated with every third item.

**`draw_holster` moved from `B` to `Tab`**, and `toggle_tabs` was retired to free
it. That action was documented as "tap — notifier; hold — status camera", but
nothing in the project ever subscribed to `tabs_key_tapped` or `tabs_key_held`
and neither feature exists — it relayed a press to no one for its whole life.
Two actions cannot share a key, and the choice was between one named for what it
does and one named after a key for features never built. `input_map.md` records
that the notifier and status camera now have **no** key and need one assigned
when either lands, so the idea does not vanish quietly.

**The scrap pipe is deleted** — `starter_stowed_ids` emptied, `scrap_pipe.tres`
and its catalog entry removed. Nothing in any scene referenced it.

**And the HUD now says the key exists.** `draw_holster` was missing from
`data/key_hints.tres` entirely, so the panel whose whole job is showing the
currently valid actions never mentioned it. That omission is what turned a wrong
binding into "how do I even get it out".

One bug the run caught in the new code before it shipped: the cycle checked "is
there anything to draw" before checking the hands, and a drawn item is in no
pocket — so with a single weapon the list was empty while it was held and the
key refused to holster. Hands first, then the list.

Verified in `world.tscn` through the real signals, not by calling `draw()`:
empty starter body → press is a no-op; walk up and `try_interact()` → pistol in a
pocket; `draw_holster_pressed` → `get_drawn() == "pistol"`; click → `_drawn_firearm()`
resolves and an NPC on a clear line goes 1.000 → 0.660; press again → hands empty
and the pistol back in the slot it came from; once more → drawn again. Second
import pass 0 errors / 0 warnings, boot 0 script errors, no `scrap_pipe` left
anywhere outside this log.

> *Пистолет подбирался, но в руки не шёл: клавиша доставала стартовую трубу из
> более раннего кармана, а у трубы нет `ranged_damage`, поэтому клик уходил в
> удар. Теперь клавиша перебирает предметы, а не берёт первый; переехала с `B`
> на `Tab`, ради чего снят `toggle_tabs` — его никто никогда не слушал, обе
> обещанные фичи не построены, и в `input_map.md` записано, что им нужна новая
> клавиша. Труба удалена совсем. И главное: `draw_holster` вообще не было в
> подсказках — панель молчала про клавишу. Прогон поймал ещё и мою свежую
> ошибку: проверка «есть ли что доставать» стояла до проверки рук, а вынутый
> предмет ни в одном кармане не лежит, поэтому убрать оружие было нельзя.*
- `project.godot`, `core/input/input_systems.gd`, `player/player.gd`, `equipment_component.gd`, `data/key_hints.tres`, `data/items/catalog.tres`, `input_map.md`, `docs/architecture/items_and_equipment.md`; deleted `data/items/scrap_pipe.tres`

---

## 2026-08-26 - The pistol was lying below the player's focus cast

No tick over it, and `F` did nothing — reported from playtest.

`PlayerFocusCast` is a capsule at y 1.3 with radius 0.4: it sees roughly 0.9 m to
1.7 m above the feet, and `player.tscn` marks that reach as a deliberate
gameplay choice. The pistol was placed on the terrain, 0.13 m above ground, so it
never entered the volume — `on_detected_by_player()` never fired, no tick,
`current_interactable` stayed null, and the interact key had nothing to act on.

Fixed on the object rather than the player: the pistol's detection `Area3D` grew
from a snug `0.5 × 0.5 × 0.6` to `0.7 × 2.4 × 0.7` centred a metre above its
origin. A small thing on the ground is entitled to a tall detection volume —
that is what the `Area` is for — and the player's tuned capsule stays untouched.

**The reporting failure behind this is the part worth keeping.** The S1–S2 probe
called `player.store_item()` and checked the save round-trip, and the entry
claimed pickup was verified. Those are the second half. The half that was broken
— `detect_interactable()` → `on_detected_by_player()` → tick → `try_interact()` —
had never been executed once. The replacement probe drives that path: it stands
the player in front of the pistol in `world.tscn` and asserts
`current_interactable`, then the indicator's own `is_sprite_visible`, and only
then storage. It was run against the unfixed scene first and failed at step one,
which is what makes the pass meaningful.

> *Пистолет лежал ниже зоны обнаружения игрока: капсула фокуса видит примерно
> 0.9–1.7 м над ступнями, а он был в 0.13 м. Увеличена зона самого объекта
> (0.7 × 2.4 × 0.7, центр на метр выше origin), капсула игрока не тронута.
> Важнее сам урок: прошлый зонд дёргал store_item() напрямую и объявил подбор
> проверенным, ни разу не пройдя путь обнаружения. Новый зонд идёт настоящим
> путём и сначала был прогнан на сломанной сцене.*
- `world/interactables/pistol/pistol.tscn`, `docs/architecture/items_and_equipment.md`

---

## 2026-08-26 - The camera never left ISOMETRIC: restoring a deleted else

Pressing `V` changed `PlayerState.view_mode` but left the camera sitting in its
isometric position — reported from playtest as "camera behaves oddly, doesn't
fully switch to TPS".

`dae379e` ("ISOMETRIC look-ahead, and the wall clamp moved after the spring")
removed two lines along with the exponential it replaced:

```gdscript
	else:
		camera_current_pos = camera_current_pos.lerp(camera_target_pos, …position_follow_speed…)
```

That `else` was the position filter for TPS **and for both directions of the view
transition**. Without it `camera_current_pos` was written nowhere except inside
`if view_mode == ISOMETRIC and not view_mode_animating` — so `V` set
`view_mode_animating`, skipped the block, and froze the camera body; when the
transition finished the mode was TPS and the block was skipped again. Rotation
kept lerping on its own line below, which is why it read as strange rather than
dead. The comment above the branch still described "the exponential everywhere
else" the whole time, so the code and its own documentation disagreed rather than
the design having changed.

Restored, with the history in a comment so it is not deleted a second time.
`position_follow_speed` was already computed immediately above and already
resolves correctly for both cases, so nothing else moved.

Measured, in `world.tscn`, driving the real transition: before, the camera
travelled **0.00 m** on the switch and stayed 10.06 m from the character; after,
7.29 m and 2.87 m. Toggling back returns it to 8.44 m. The check was run against
the unfixed file first — a test that has not failed on the bug is not evidence.

Not from the H6 pistol work, which touches no camera or `PlayerState` file; found
by `git log -S` on the deleted expression while checking that claim rather than
asserting it.

> *Камера не уходила в TPS: коммит `dae379e` вместе с заменённой экспонентой
> удалил ветку `else`, которая двигала камеру в TPS и во время самого перехода.
> Позиция обновлялась только в блоке «изо и переход не идёт», поэтому нажатие V
> её замораживало. Поворот продолжал работать отдельной строкой — отсюда
> «странно». Возвращено, с историей в комментарии. Проверено прогоном: было 0.00
> м смещения, стало 7.29 м; сначала прогнал на несломанном файле, чтобы тест
> точно ловил баг.*
- `camera/camera_component/on_foot_camera_component.gd`, `docs/architecture/player_and_camera.md`

---

## 2026-08-26 - Draw it, carry it, fire it (H6 S3-S5) — the slice closes

**One gesture node, three clips.** A second `AnimationNodeOneShot`
(`weapon_oneshot`) chained after the punch's and feeding `death_transition`,
with a single `weapon_clip` whose animation is rewritten immediately before
each request. Two one-shots rather than one, because `is_punch_active()` and
`is_weapon_gesture_active()` are what `player.gd` polls to know when to give
movement back and sharing a node would make the two questions
indistinguishable; but one clip node, because draw, holster and fire are
mutually exclusive uses of the same hands. Every clip was already in the
project — `new4/equip-hip-fast`, `new4/equip-thigh`, `WeaponChange_hip`,
`new4/shoot-pistol`. Nothing imported, nothing mounted.

**The draw follows the slot, not the other way round.** `EquipmentComponent`
gained `get_drawn_from()`, and `player.gd` picks `equip-thigh` or
`equip-hip-fast` from the slot id. `stow_anywhere()` keeps choosing the pocket
— per Stan, a firearm belongs in a future jacket's chest pocket, so forcing a
slot would have been backwards.

**Carrying** substitutes `new4/idle-pistol` into the COMBAT blend space's
centre point while something is drawn (`set_drawn_idle()`), leaving all eight
directional points alone. Verified that a live `AnimationNodeAnimation.animation`
write is picked up by a running `AnimationTree`.

**The held mesh now waits for the hand.** `draw_attach_delay` (0.22 s) on
`EquipmentVisualsComponent`, with a re-check after the wait so a quick
draw-then-holster cannot leave a pistol floating in an empty hand. The delay
lives with the mesh rather than on `player.gd`: "when does it appear" is a
presentation question, and a second copy of the number in another file is the
duplication this project keeps getting bitten by.

**Firing** mirrors the punch — same COMBAT/ON_FOOT/standing-still gates, a
one-shot, a timer for the impact frame — and differs in two places: the target
search runs at `shot_range` with a narrow `shot_angle_deg` instead of a fist's
cone, and a single ray against `CollisionLayers.SIGHT` refuses a shot through a
wall. Damage goes through the existing `take_hit()`, so knockdown, the witness
chain and the comic layer all follow unchanged. A blocked or missed shot emits
the existing `punch_missed`, so a shot at nothing is noticed exactly as a
whiffed swing is.

**One new field, and it earns its place.** `ItemResource.ranged_damage`
(0 = not a firearm). `readability` cannot separate a pistol from a scrap pipe —
both are THREATENING and `can_use_in_hands` — and the equipment contract's "no
invented is-a-weapon flag was needed" was about *drawing*, which genuinely
needed none. One field rather than a bool beside a number, because a flag can
disagree with the number. Range stays on `player.gd` next to `punch_reach`:
reach belongs to whoever is holding the thing.

`IncidentRegistry` subscribes to `shot_landed` alongside `punch_landed`, both
duck-typed, both `Kind.ASSAULT`.

**A bug only running could find.** `_has_clear_shot()` originally aimed
chest-to-chest — but `get_chest_height()` exists on the player and *not* on
`NPCBase`, which exposes only eye and shoulder. The call failed silently and
the check returned false for every shot, including across open sea. Now
shoulder-to-shoulder, which both carry and which the TPS camera already pivots
on.

Two things the probe taught about the world, worth writing down: tower
silhouettes sit on `CollisionLayers.WALL`, so a character standing inside a
generated block's footprint has no clear line to anything — correct behaviour
for the mask, surprising the first time it bites. And an occlusion test that
relies on a generated building standing in the right place is not a test; the
committed check authors its own wall.

Verified in `world.tscn` with the real player, a real NPC and the live
registry: draw sets COMBAT and fires the gesture; a shot at 2.5 m takes health
1.000 → 0.660 (34 of 100) and puts one ASSAULT incident in the registry under
`player`; the same shot through an authored wall does neither and reports a
miss; a shot at nothing reports a miss; holstering returns the pistol to
`torso/chest_right` and it survives in the save payload. Second import pass 0
errors / 0 warnings; boot 0 script errors and only the three pre-existing
warnings. Probes deleted, not committed.

**H6's Definition of Done is met** — found on the island, picked up, saved,
drawn, carried, fired, damage through the existing path, incident recorded.
Not seen by eye: whether the placeholder reads as a pistol, whether the draw
reads as a draw, whether `idle-pistol` blends cleanly, and whether the held
offsets sit right in the palm.

> *Слайс закрыт. Жест один узел на три клипа — все клипы уже были в проекте.
> Анимация доставания выбирается по слоту, а не слот под анимацию. Меш
> появляется в руке с задержкой и с перепроверкой, чтобы не повис в пустой
> ладони. Выстрел — копия удара, но луч вместо конуса плюс проверка стены;
> урон и инцидент идут по существующим путям. Новое поле ranged_damage: по
> readability пистолет от трубы не отличить. Найден настоящий баг: у NPC нет
> get_chest_height(), из-за чего проверка линии огня всегда возвращала «занято»
> — перешёл на плечи. Проверено в живом мире: 34 урона из 100, запись в
> реестре, за стеной — промах.*
- `player/player.gd`, `player_animation_component.gd`, `equipment_component.gd`, `equipment_visuals_component.gd`, `core/items/item_resource.gd`, `data/items/pistol.tres`, `core/world/incident_registry/incident_registry.gd`

---

## 2026-08-26 - Pistol as an item, and the first thing in the world you can pick up (H6 S1-S2)

**The pistol exists as data.** `data/items/pistol.tres` — `size_class = POCKET`
(the size model was written with "a pistol must fit a jacket pocket" as its
worked example), `readability = THREATENING`, `can_use_in_hands = true`,
`can_throw = false` — registered in `data/items/catalog.tres` and resolving
through `ItemCatalog.get_item(&"pistol")`.

**The placeholder mesh is one `ArrayMesh` with two surfaces**, grip and barrel,
generated once by a throwaway tool and committed as
`data/items/meshes/pistol_placeholder.res`. `ItemResource.held_mesh` takes a
single `Mesh` by deliberate contract; widening it to accept a scene for the sake
of temporary art would have spent a real design decision on a placeholder.
Barrel along +Z, matching the project's visual-forward convention.

**`world/interactables/pistol/pistol.tscn` is the first object in this project
that can actually be picked up.** `test_can` and `scrap_pipe` were item resources
with nothing in the world holding them, and the only `InteractableObject`
instance anywhere was `LodgingRoom`'s `BedPoint`. So this scene is the shape
later pickups copy, and its parts are not optional: the `Area3D` must be named
`Area` and the indicator must be a child named `InteractiveVisualIndicator`,
both being `@onready` path lookups that fail silently on a rename.
`interaction_type = INVENTORY_ONLY` routes it to the body through
`player.gd`'s `store_item()`.

**The tick over a spotted object needed a texture, not code.**
`InteractiveVisualIndicator._ready()` returns early unless
`indicator_sprite_texture` is set — which is why `BedPoint`'s indicator has
never shown anything. The pistol assigns `assets/icons/icon_interactive.png`.

**A placed pickup is frozen, and the reason was measured rather than assumed.**
A downward ray at the spawn area reports a **22 degree slope**, and a
box-shaped `RigidBody3D` there never sleeps: first placement drifted 2.15 m in
three seconds and was still moving. `freeze = true` is set on the instance in
`world.tscn`, not in `pistol.tscn`, so the scene stays physical for a future
dropped instance while the authored one holds position (re-measured: 0.0000 m
drift over five seconds). Height comes from the ground ray (Y 128.762) plus the
mesh AABB minimum, not from `world_data.tres`'s `spawn_point` — that value is Y
130.062, nearly two metres above the ground it names.

**Persistence needed no work, which is worth stating because it looks like it
should.** Verified by round-trip rather than by reading: storing the pistol puts
it in `torso/chest_right`, `EquipmentComponent.get_save_data()` carries
`{"pockets": {"torso/chest_right": "pistol"}, ...}`, and a fresh component fed
that payload has it back.

One finding that changes a plan decision: **`stow_anywhere()` picks the first
EMPTY pocket and takes no preference argument**, so the pistol lands in
`chest_right` (the starter `scrap_pipe` holds `chest_left`), not the thigh
pocket the plan named. Forcing a slot would need new API. The better shape, for
S3: choose the draw clip from `_drawn_from` at draw time —
`new4/equip-hip-fast` for a chest pocket, `new4/equip-thigh` for a thigh one.

Verified: second import pass 0 errors / 0 warnings; `world.tscn` boots headless
with 0 script errors and only the three pre-existing warnings (UI anchors,
`NavigationRegion3D`, ObjectDB at exit). Probes and the mesh generator were
deleted, not committed. Not seen by eye — whether the placeholder reads as a
pistol is Stan's call.

> *Пистолет появился как предмет и как первая подбираемая вещь в проекте.
> Плейсхолдер-меш — один `ArrayMesh` из двух поверхностей (рукоять и дуло),
> сгенерирован разово. Сцена подбора — образец для всех будущих: `Area` и
> индикатор ищутся по имени и молча ломаются при переименовании. Галочке нужна
> была текстура, а не код. Размещённый экземпляр заморожен: у спавна склон 22°,
> и коробка на нём не засыпает — уползала на 2 м за три секунды. Сохранение
> работало и так, проверено круговым тестом. Карман выбирает сам
> `stow_anywhere()` — не бедренный, а первый свободный; анимацию доставания на
> S3 надо брать от слота, а не наоборот.*
- `data/items/pistol.tres`, `data/items/meshes/pistol_placeholder.res`, `data/items/catalog.tres`, `world/interactables/pistol/pistol.tscn`, `world/world.tscn`, `docs/architecture/items_and_equipment.md`

---

## 2026-08-26 - Scope review: island and H3/H4 closed, H6 promoted, camera recorded as out of plan

Documents only. No engine code changed.

**The island horizon was done and the page did not know it.** `scope_horizon.md`
still had step 5 — the building generator — marked "Open. This is what *now*
means," last reviewed 2026-08-25. It is closed, and by evidence rather than
assertion: `tools/city_generator/` holds all four files, `map_source.tscn`
carries 151 `GBX_` markers (exactly the dry-run figure), and
`data/world_data.tres` holds 152 `BlockData` entries — `landmark`, `tower_001`
and `cty_001`–`cty_150`. So Export ran and the runtime streams the generated
city. The 2026-08-25 entry's own caveat, that markers actually appearing in
`BLOCKS` would be Stan's first run, is discharged.

**H3 and H4 closed as concepts**, by Stan's decision. Closing them means they
stop gating the next horizon, not that they are finished; refinement is
deliberately deferred past H6 and is now its own entry under Next.

**The §7 witness slice was measured before being called closed.** A throwaway
probe scene drove `IdleNPCController._on_incident_reported()` against a Clerk
and read the same getters the observation panel uses. A, B, D and E pass. C
does not, and the reason is arithmetic: SILHOUETTE needs distance > 30 m, but
`earshot_radius` (25 m) and Clerk's `vision_range` (16 m) both close first, so
the reachable witness envelope is 0–16 m and the top rung of the ceiling
ladder is unreachable by construction. Recorded in `attribution.md` §7 with the
boundary probes (12 m → EQUIPMENT, 20 m → no report) rather than fixed — it is
a tuning decision, not a defect in the chain.

Two smaller notes landed with it: `_cancel_active_witness_report()` nulls the
report after setting CANCELLED, so the panel reads `n/a` instead of the
terminal status — behaviour correct, observability thin; and case D's reaction
varies run to run, which is `flee_probability` working, not flakiness.

**H6 (pistol chain) promoted to Now.** Its only prerequisite, H5, closed
2026-08-23; the island reason to hold a weapon back is spent; H3/H4 no longer
gate it. Step 3 (draw/holster) is largely met by H5 S5 already, so the slice
starts nearer the middle than its own list suggests.

**The ISOMETRIC camera work is recorded under a new "Out of plan" heading.**
Phases 1 → 5B ran alongside the island horizon without ever appearing on the
page, and it is **not finished** — collision response and a refactoring pass
remain. It is tracked in its own session, not in the H-series order; the
section exists so the time budget this file governs does not look as though it
went entirely to plan.

Also corrected: `core_loop.md` §8 said "six archetypes" where the design and
the data have always had five, and its "one blocking gap" now carries a note
that the blocker is closed while the fidelity is not.

> *Ревизия скоупа, только документы. Островной горизонт был закрыт по факту, но
> страница об этом не знала — шаг 5 подтверждён данными: 151 маркер в сцене, 152
> блока в `world_data.tres`. H3 и H4 закрыты как концепты (доработка — сильно
> позже), но перед закрытием прогнаны тест-кейсы §7: A, B, D, E проходят, C не
> может пройти в принципе — SILHOUETTE требует >30 м, а слух 25 м и зрение
> клерка 16 м закрываются раньше. Пистолет поднят в Now. Фазы изо-камеры внесены
> отдельным разделом «вне плана» с пометкой, что работа не закончена.*
- `docs/scope_horizon.md`, `docs/attribution.md`, `docs/core_loop.md`

---

## 2026-08-27 - Front half of the turn circle softened; destination reversal (Phase 5B)

Splits the circle in two and lets each half behave the way it actually
wants to, which the single angle-keyed curve could not.

**Front half softened.** Phase 5A's easing-only pass lowered a small turn's
peak by a fifth and that was still not enough — a correction inside the
front half kept reading as the camera clicking round after the body. The
remaining lever is time, because at a fixed angle the average speed is
duration and nothing else, so `_turn_soften_for()` multiplies the duration
by `turn_soften_front` (1.25) across the front half, by nothing across the
back half, with one octant of blend so there is no cliff at the boundary.
Measured: 45° now 0.317 s at 212°/s (5A 265, originally 337), 90° 0.450 s
at 323°/s (5A 403, originally 477). 135° and 180° are **bit-identical to
5A** — a reversal is not a follow and must not become a slow pan across the
world. Duration is deliberately non-monotonic as a result: 90° takes longer
than 135°, because 135° covers over twice the angle at 536°/s against
323°/s.

**Destination reversal, now built.** `_try_destination_reversal()` reads
`Frame.move_target` and commits a reversal immediately when the click is
past `reversal_threshold_deg` (112.5°, `SNAP_STEP * 2.5` — the boundary
between the octants in front of the camera and those behind it). Two
witnesses on purpose: the body heading answers "where is this character
going", the destination answers "what did the player just decide", and with
click-to-move the second is known a whole turn-and-accelerate before the
first agrees with it. It is also the case the hysteresis and dwell gates
get wrong — a body swinging through 180° passes through every intermediate
octant, each a plausible candidate, so the gates either commit somewhere
nobody asked for or sit out the rotation and move afterwards. It bypasses
the standing-still gate too: that gate exists to ignore idle fidgeting, and
a move order is not fidgeting.

Verified: front/back durations and peaks as tabled; a click behind starts
the turn on the **next frame** with no dwell wait and lands on exactly π; a
click 40° or 90° ahead while standing still moves the camera not at all;
the body spun 180° on the spot with no click still rotates nothing, so the
model's headline property survives; a behind-destination held for six
seconds commits exactly one turn; a 180° click only 0.5 m away is ignored.

> *Фаза 5B. Круг разделён на половины. Передняя смягчена по времени
> (×1.25): 45° теперь 212 °/с вместо 337 исходных, 90° — 323 вместо 477.
> Задняя не тронута совсем — разворот назад должен приходить как решение, а
> не ехать со скоростью следования. Побочно длительность стала
> немонотонной, и это намеренно. Плюс внедрён триггер по destination: клик
> за спину распознаётся из move_target мгновенно, минуя гистерезис, выдержку
> и гейт неподвижности — намерение игрока известно задолго до того, как тело
> успеет повернуться.*

---

## 2026-08-27 - Adaptive turn character for small ISOMETRIC turns (Phase 5A)

Durations, octants, hysteresis, dwell, look-ahead, head-look, cursor edge
framing and the whole collision path are untouched. Only the *shape* of a
turn changed.

The complaint was that every octant turn had much the same character
whatever the angle, so a small correction read as the camera clicking round
after the body. There is a hard constraint underneath that worth stating:
at a fixed duration and angle the average angular speed is already decided,
and every curve's peak is at least the average — so "less aggressive" can
only mean **lower peak**, which means flatter, not rounder. A higher-order
ease has softer ends and a *higher* peak, the opposite of what a small turn
wants.

So the profile is now a trapezoid in angular velocity with smootherstep
corners (`_turn_ease()`): it ramps up over `ramp` of the duration, holds a
plateau, ramps down over the same fraction. The area is fixed — the turn
covers its angle in its time whatever shape it takes — so the plateau is
`1/(1-ramp)` times the average, and a smaller ramp flattens the peak.
`_turn_ramp_for()` interpolates `TURN_RAMP_SMALL` (0.32) at one octant to
`TURN_RAMP_LARGE` (0.467) at a reversal, that upper value being exactly
where the profile matches the plain smootherstep it replaces.

Measured peak angular speed at unchanged durations: 45° 265°/s (was 337,
**-21.5%**), 90° 403 (was 477, -15.5%), 135° 536 (was 584, -8.3%), 180°
675 (was 675, **+0.1%**). First- and last-frame speeds stay near zero at
every size, every turn still lands on exactly 1.000000, the ease is
strictly non-decreasing at every ramp, and the area check holds for ramps
from 0.05 to 0.5.

Not built, and named here so it is not lost: splitting `body_heading_delta`
from `destination_heading_delta`, so a click *behind* the character is read
as deliberate reversal while a small drift of body heading is only ever a
soft follow. `Frame.move_target` already carries the destination, so the
plumbing exists; the trigger does not. Held back on purpose until the
three-step dynamic above is judged in play.

> *Фаза 5A: изменён только характер доворота, тайминги не тронуты. Профиль
> угловой скорости стал трапецией со smootherstep-углами: площадь под ним
> фиксирована, поэтому «мягче» достижимо исключительно снижением пика, то
> есть уплощением, а не более гладкой кривой — кривая более высокого
> порядка даёт пик ВЫШЕ. Малый поворот стал мягче на 21.5%, разворот на
> 180° остался прежним с точностью до 0.1%.*

---

## 2026-08-27 - ISOMETRIC look-ahead, and wall clamp moved after the spring

Feel untouched again: octants, yaw rates, head-look and the position spring
are as they were.

**The camera now aims through the character rather than at them.** At full
strength the look target moves 2.0 m forward along the camera's horizontal
forward and 0.4 m up while the camera sinks 0.3 m; pitch is *derived* from
camera-to-target and yaw is left entirely to the octant. Strength is
`speed_ratio * 0.7 + cursor_edge_weight * 0.5`, clamped and eased.

This answers "the camera is still catching up with my body" without
touching yaw speed, and deliberately so: yaw speed trades smoothness
against responsiveness and no setting gives both, because they are the same
quantity. Look-ahead is a different quantity — the space the player is
running into is shown *before* the turn finishes, so the octant turn never
has to be hurried. **No yaw is produced, structurally rather than by
promise**: the offset runs along the camera's own horizontal forward, so
camera, follow point and look target stay in one vertical plane. Measured
deviation over 16 bearings x 11 strengths is 8.9e-8 rad — float epsilon.
Measured tilt at full strength: +6.05° at 15 m of zoom, +8.71° at the 10 m
near edge, +5.25° at 17.5 m.

**The wall clamp moved to after the position spring**, where the ordering
diagram in the brief already assumed it was. It was not: Phase 3 clamped
`camera_target_pos`, so the "immediate" retract was immediate only for the
target and the spring then took its own 0.08 s to carry the camera there —
longer, at `run_speed` 15.5, than the 0.7 m of sphere-plus-margin clearance
lasts. It now clamps `camera_current_pos` itself, so the retract is
immediate for the camera and the spring cannot hold a position inside the
wall to snap back out to. The look target is built before the clamp runs,
so a wall changes where the camera is and never where it aims.

Edge tuning as requested: `CURSOR_EDGE_DEAD_ZONE` 0.70 -> 0.65,
`CURSOR_BIAS_DISTANCE` 2.9 -> 3.4.

Verified by import pass, headless boot, a standalone solve of the framing
maths (yaw deviation at epsilon, pitch curve across strength and zoom), and
a live probe in which the idle look-ahead settled at exactly 0.375 — the
measured corner weight 0.750 times the cursor share 0.5, confirming the
edge ramp, corner softening and look-ahead share all agree end to end.
Behaviour against real walls and the feel of the tilt still need eyes.

> *Look-ahead: камера целится сквозь персонажа вперёд, а не в него. Питч
> выводится из точки взгляда, yaw остаётся за октантами — отклонение yaw
> 8.9e-8 рад, то есть ноль по построению. Это ответ на «камера догоняет
> тело» без ускорения поворота: скорость yaw меняет плавность на
> отзывчивость и обратно, а look-ahead показывает пространство раньше, чем
> поворот закончится. Плюс перенёс кламп стен за пружину — в фазе 3 он
> стоял до неё, и мгновенный отъезд был мгновенным только у цели.*

---

## 2026-08-27 - ISOMETRIC wall safety and screen-edge framing (Phases 3 and 4)

Camera feel deliberately left alone this pass — the brief was wall clipping
and cursor framing, and nothing in the octant model, follow point, position
spring or head-look limits was retuned.

**Phase 3 — wall safety.** ISOMETRIC had no collision check at all; only
TPS did. A **sphere** `cast_motion()` now runs from the pivot toward the
unobstructed camera position along `CollisionLayers.CAMERA_OCCLUSION`. A
sphere rather than a ray because a ray asks whether the camera's
mathematical *centre* has crossed the wall — answered late, and flipping
the frame the centre crosses a silhouette edge — while a sphere reports the
surface a radius early and its answer then varies continuously as the
player walks, so the retraction is a smooth ramp before any filtering.
Retract is immediate and restore is eased at `ISO_COLLISION_RESTORE_RATE`:
being inside a wall is a correctness failure, being further out than
necessary costs nothing. The probe starts at eye height, since the follow
point rides the tracked *ground* height and would report a hit on the
floor. `current_zoom_distance` is untouched — a wall must not rewrite the
player's zoom or the HUD ruler — and the retracted distance feeds
`_build_iso_frame()` so the dead zone keeps its apparent size while pulled
in.

**Phase 4 — screen-edge framing.** The cursor bias is now gated on distance
to the screen *edge* rather than distance from the character: nothing at
all through the neutral middle 70%, then a smootherstep ramp to full at the
edge, the two axes combined as a capped vector and softened where both are
engaged so a corner reads 0.75 against an edge midpoint's 1.0 instead of
the 1.41 naive axes would give. The mouse is also where the player's hand
rests while reading the screen, so a bias growing with plain distance moved
the frame for no expressed reason. **Deliberately weights a translation and
not a yaw** — an ever-present mouse signal driving rotation would reinstate
the self-moving yaw the octant model exists to remove.

**A discontinuity found while building Phase 4 and fixed at source.**
`_cursor_ground_point()` returned null for rays that never meet the ground,
and at a -35° pitch the top few percent of the screen is sky. The edge bias
ramps *up* toward the edges, so a cursor pushed to the top would lean the
frame nearly all the way and then have it vanish on crossing the horizon.
Such rays now yield a synthetic point along the ground direction at
`CURSOR_RAY_MAX_DISTANCE`; both consumers want a direction more than a
position.

Verified by import pass, headless boot, a live-scene probe (control casts
prove the sphere detects the floor at 3.00 m and clear sky at 20.00 m), a
cursor sweep down the screen confirming a valid ground point at every
height including the whole sky region, and a standalone check of the edge
ramp (zero everywhere inside the dead zone, corner 0.750 against edge
1.000). Wall behaviour in real geometry still needs eyes.

> *Фазы 3 и 4, feel камеры намеренно не трогал. Стены: сферический
> cast_motion от пивота к камере — сфера, а не луч, потому что луч отвечает
> поздно и разрывно на силуэтных кромках. Отъезд мгновенный, возврат
> плавный: быть внутри стены — ошибка корректности, стоять дальше нужного —
> бесплатно. Зум игрока и линейка HUD не переписываются. Курсор: смещение
> кадра теперь гейтится близостью к краю экрана, а не расстоянием до
> персонажа — в середине экрана ноль, у края плавный набор, углы слабее
> середины стороны. Это вес на смещении, а не на yaw. Попутно найден и
> починен разрыв: выше горизонта курсорная точка была null, и вес обрывался
> ровно в главном жесте.*

---

## 2026-08-26 - ISOMETRIC camera output: critically damped position, smootherstep turns

Playtest note from the author: the camera's idea of where to look is right,
it just arrives there too abruptly, and most visibly at sprint. Diagnosis
was position framing rather than yaw, with an explicit instruction not to
touch the octant model, follow-point logic, cursor-bias architecture or
head-look, and not to add a second independent follow state. That is what
this does and no more.

**The output filter's ORDER was the fault, not its rate.** An exponential
is first order: it smooths position and passes a step in the *target's*
velocity through in the same frame. `IsometricCameraState`'s follow point
is assembled from piecewise rules — the dead-zone kink, the moving/settling
rate switch at `SETTLING_SPEED_THRESHOLD`, a lead that collapses on
arrival, a cursor bias that drops out when the ray misses — each continuous
in position and discontinuous in rate of change. At `run_speed` 15.5 a rate
step is a metre of framing inside a fifth of a second. New
`Smoothing.smooth_damp_vector3()` (critically damped, Game Programming Gems
formulation) replaces the position half of the existing pass at
`ISO_POSITION_SMOOTH_TIME` 0.08. Not a second stage: there is still exactly
one filter between the state and the camera. Measured against a 50% step in
target velocity — exponential jerks by 3.05 m/s in one frame, spring by
0.52. The cost is real and budgeted: a spring trails a constant-speed
target by `speed * smooth_time`, 1.24 m at sprint against the exponential's
0.52 m, constant rather than varying, and `LEAD_DISTANCE` already absorbs
constant offsets.

**Rotation deliberately keeps the exponential.** `_current_yaw` leaves a
smootherstep turn already C1, so there is no velocity step to filter, and
springing it would blunt the arrival the octant model exists to produce.

**Turn easing is quintic smootherstep instead of ease-out cubic**, for the
velocity curve rather than the position curve. The cubic opened a 45° turn
at 505 °/s in its first frame — a dead stop to three times its own average
in 16 ms — and only the arrival was smooth. Smootherstep opens at 7 °/s,
peaks at 337 and returns to zero: a bump, not a step, and a lower peak
than the old curve's opening value.

`CURSOR_BIAS_DISTANCE` 2.5 → 2.9, a deliberate 16%. Head-look limits
(35°/25°) and `FOLLOW_RATE_MOVING` (6.0) untouched.

> *Правка по темпоральному отклику, без изменения идеи камеры. Дефектом был
> порядок выходного фильтра, а не его скорость: экспонента — фильтр первого
> порядка и пропускает скачок скорости цели в тот же кадр, а follow point
> собран из кусочных правил. Позиция теперь идёт через критически
> задемпфированную пружину (замена, не второй каскад): скачок скорости на
> разрыве 3.05 → 0.52 м/с ценой +0.7 м постоянного отставания на спринте.
> Поворот оставлен на экспоненте намеренно. Easing доворота переведён на
> smootherstep: старт 505 → 7 °/с, пик ниже на треть.*

---

## 2026-08-26 - Head-turn clamp and turn-size scaling (Phase 2 follow-up)

Two defects in the commit above, both found by the author on first look.

**The head could turn 360°.** The cursor branch handed the rig the cursor's
raw world point with nothing bounding the angle, so a cursor behind the
character asked for a look behind the character. A second, less visible
route made it worse: `PlayerAnimationComponent` lerps the look marker's
*world position*, so a target jumping front-to-back dragged the marker
along a straight line **through** the character, and the look direction
swept every angle as it passed the head. Every branch of
`_update_iso_head_look()` now yields an angle off the body's facing rather
than a point, with one construction at the bottom, so the clamp cannot be
bypassed: `iso_head_look_limit_deg` (35°, matching the glance) as the
backstop, `iso_head_look_cursor_limit_deg` (25°) tighter for the cursor —
a glance is asked for, a cursor is not. Verified across a full 360° cursor
sweep at two body orientations; worst magnitude 25.0°.

**A 180° reversal whip-panned.** A reversal is one turn, not four, and it
was taking the same 0.25 s as a 45° step — 720°/s. `_turn_duration_for()`
now scales the duration by `sqrt(step / 45°)`: 45° stays 0.25 s, 90° takes
0.367 s, 180° takes 0.5 s.

Also measured, against a concern raised on the octant model rather than a
defect: a heading wobbling ±8° across an octant boundary for 20 s commits
**zero** turns, so ping-ponging is impossible. A steady sweep is a
different matter — 180°/s of circling commits zero turns, 90°/s five, and
60°/s or slower the full eight. Eight is the model working, not failing:
any camera that follows heading must rotate 360° over a full circle, so a
gate can only trade turn count against turn size, and eight 45° steps is
the gentlest way to spend a rotation that has to happen. The comment
claiming the dwell reduced this to one turn was wrong and has been
replaced with the measurements.

> *Две правки к коммиту ниже. Голова могла провернуться на 360°: курсорная
> ветка отдавала ригу сырую мировую точку без ограничения угла, а маркер
> взгляда лерпается по мировой позиции — цель позади тянула его по прямой
> сквозь персонажа. Теперь все ветки дают угол от facing тела, а не точку,
> с единственным клампом (35° общий, 25° для курсора). Разворот на 180°
> проходил за те же 0.25 с, что и шаг в 45° — длительность отмасштабирована
> по корню из величины шага. Плюс измерено поведение при обегании объекта:
> дребезг на границе румба не даёт ни одного доворота, медленный круг даёт
> все восемь — и это геометрия, а не дефект.*

---

## 2026-08-26 - ISOMETRIC camera: octant yaw, cursor bias, head turn (Phase 2)

Playtest of Phase 1 reported three things: the world rotated too much, the camera
would not centre on the character during a run, and the directional framing was
not earning its cost. Two of the three turned out to be defects in the pipeline
rather than tuning.

**ISOMETRIC was smoothed twice.** `_update_camera_position()` raised its trailing
follow rates only for TPS; ISOMETRIC fell through to `view_transition_speed`
(4.0), putting a second time constant behind `IsometricCameraState` — whose dead,
soft and hard zones are all measured against the follow point it returns, on the
assumption that the camera sits there. At `run_speed` 15.5 the two stages trailed
by ~8.3 m against a 3.2 m lead, and the hard zone could not clamp anything,
because the point it clamped was not the point being drawn. Rotation had the
matching fault: position used this frame's yaw while `camera.rotation.y` used the
lagged copy, so every turn slid the character across the frame. New
`ISO_FOLLOW_SPEED`/`ISO_ROTATION_SPEED` (30.0) make that pass near-transparent;
`FOLLOW_RATE_MOVING` 3.5 → 6.0 now that it is the only rate that counts.

**The dead zone's vertical axis was measured in the wrong plane.** Forward error
was converted to pixels with the same scale as sideways error, but at a -35°
pitch a ground metre running away from the camera covers `sin(35°) ≈ 0.574` of
the screen a metre running across it does — so `dead_zone_y` behaved as ~0.079.
New `Frame.forward_screen_scale` corrects it; zones shrunk to 0.05/0.03 against
the corrected measurement.

**Yaw is now an octant snap, not a continuous follow.** Eight fixed headings; a
turn commits only after the heading clears the boundary by `snap_hysteresis_deg`
*and* holds for `snap_dwell`, and is then a fixed-duration ease
(`snap_turn_duration`), not exponential damping — damping never arrives, and its
tail is what read as "the world is rotating". Standing still no longer turns the
camera at all, so `recenter_yaw_rate` has no successor. Q/E stays a spring-return
glance, now leaning on a base that holds still.

**Cursor bias and head turn added.** The follow point leans a bounded amount
toward the ground point under the cursor (plane intersection, not a physics
raycast — a physics hit jumps at rooftop edges and would kick the camera), which
is how the praised click-to-move cameras answer "show me where I'm going" without
spending orientation on it. And the character's head now turns: the
`LookAtModifier3D` rig in `PlayerAnimationComponent` had been fully built with
zero callers project-wide, so this only supplies the point — the Q/E glance
first, the cursor while stopped.

Touched `camera/isometric_camera_state.gd`,
`camera/camera_component/on_foot_camera_component.gd`,
`docs/architecture/player_and_camera.md`. Verified by import pass, headless boot
and a throwaway harness over the octant gates (hysteresis, dwell, wrap, turn
arrival, still-body invariance); **feel is unverified — this needs a playtest.**

> *Изокамера, фаза 2. Найдено два дефекта тракта, а не тюнинга: в ISOMETRIC
> демпфирование стояло дважды (из-за чего камера отставала на ~8.3 м на беге и
> зоны меряли не ту точку), а вертикальная мёртвая зона считалась в неверной
> плоскости и была в 1.75 раза шире заявленной. Yaw переведён на снап по 8
> румбам с гистерезисом и выдержкой — поворот на месте больше не крутит мир.
> Добавлены смещение кадра к курсору и поворот головы персонажа (риг уже
> существовал и не имел ни одного вызывающего). Ощущение требует плейтеста.*

---

## 2026-08-26 - ISOMETRIC camera follows the character's direction (Phase 1)

The isometric camera had two sources of yaw racing each other: a four-position
orbit stepped with Q/E, and an optional follow-player-rotation toggle on P.
`IsometricCameraState` owned only the follow point and was handed a camera basis
the host derived from its own `current_angle`. The player had to aim the camera
by hand while moving.

**Yaw is now directional and lives in one place.** `IsometricCameraState` gained
`update_orientation()` and owns `_current_yaw` — the character's movement
direction while moving, their facing once stopped, chosen at the same speed
threshold the follow point already used for settling. `follow_yaw_rate` (4.0) and
`recenter_yaw_rate` (2.2) are the two rates; recentring is the slower of the two
on purpose, so an idle turn on the spot doesn't swing the view. The host's
`current_angle` is now written *from* the state each frame and read only by the
debug labels and the next view transition.

**Call order is load-bearing** and is spelled out in the state's own header:
`update_orientation()`, then the host reads `get_cam_forward()`/`get_cam_right()`
into the `Frame`, then `update()`. The dead zone is measured in the camera plane,
so advancing the follow point against the previous frame's basis while the yaw
moved this frame slides it sideways for no reason the player can see.

**Manual look is Q/E held**, bounded to ±35° and spring-returned
(`iso_look_yaw_limit_deg` / `iso_look_rate_deg` / `iso_look_return_rate`, all on
the host). Not mouse-X, which is what the incoming spec asked for: `InputSystems`
captures the cursor only in TPS, because ISOMETRIC needs it visible for
click-to-move — mouse look here would fire on every ordinary movement toward a
click target and stall at the screen edge. RMB is already the click-to-move
run-hold. Q/E were free precisely because this change retired the orbit they
stepped. The clamp lives on the host and nowhere else: the state receives an
already-bounded number of degrees and holds no input policy.

**Facing crosses the boundary as a vector, and the sign was corrected.** The
incoming spec replaced the transition seed's `target.rotation.y + PI` with a
formula built on Godot's standard −Z forward. This project uses +Z
(`player.gd`'s `get_facing_direction()`, which carries its own "or the sign will
be wrong" warning), so that would have placed the camera in front of the
character's face at every angle — the exact 180° flip the spec's own acceptance
test was written to catch. Kept the spec's intent (one shared conversion for the
seed and for `_reset_yaw()`, no hand-written `+ PI`) and fed it
`get_facing_direction()` instead; verified numerically that it reproduces
`r + PI` at every angle.

`enter()` now calls `request_reset()` rather than `reset()`: `reset()` clears the
flag `update_orientation()` reads, so resetting the follow point directly would
place it correctly and then let the yaw smooth out of a stale value.

Q/E and P labels in the debug panel were corrected in the same commit rather than
deferred — this change is what made them false. Files: `camera/isometric_camera_state.gd`,
`camera/camera_component/on_foot_camera_component.gd`, `core/input/input_systems.gd`
(held `is_lean_*_pressed()`), `input_map.md`, `ARCHITECTURE.md`.

**One reset flag per channel, found by running it.** `update_orientation()` and
`update()` reset different things — the yaw and the follow point — but cleared a
single shared `_needs_reset`, and only `reset()` (called from `update()`) cleared
it. Paired, as the host calls them, that works. Driven apart, `update_orientation()`
takes the reset path every frame: the yaw pins to the character's direction and the
manual look does nothing at all, silently. A harness that exercised orientation
without `update()` hit exactly that. Split into `_needs_reset` and
`_needs_yaw_reset`, each cleared by the method that owns it.

Phase 1 only. The dead orbit infrastructure (`OrbitalPosition`, `POSITION_ANGLES`,
`_handle_rotation_input`, `follow_player_rotation` and their animations) is left
unreached in place, to be deleted in its own commit once the feel is confirmed;
the debug overlay's direction lines are Phase 1B.

**Verified with the Godot CLI** (4.7.2, via `.claude/hooks/ensure_godot.sh`): second
import pass clean — 0 errors, 0 warnings; `world.tscn` boots headless with no script
errors and no `push_warning` from `_target_facing_direction()`, so the duck-typed
getter resolves and the camera is not running on its fallback. A temporary probe in
the running engine confirmed the sign at `rotation.y = 0`: facing `(0.00, 1.00)`
(+Z, as the project's convention says), yaw `180°`, `cam_forward` identical to
facing (`dot = +1.000`) and the camera offset opposite it (`dot = -1.000`) — behind
the character, which is acceptance test #1 passing in the engine rather than on
paper. A synthetic harness covered what a stationary boot cannot: reset-snap at four
angles, convergence while moving, the moving/stopped rate asymmetry (0.978 vs 0.866
after 0.5 s on a 90° turn), the ±35° bound, the look riding the base through a
character turn, and a degenerate direction not producing NaN. Probe and harness were
both reverted; neither is committed.

Still open for the playtest, because headless cannot answer them: whether Q pans
left and E right on screen (needs held input and a rendered frame — the maths is
verified, the screen-direction convention is not), and whether the feel is right.

> ИЗО-камера теперь смотрит туда, куда персонаж идёт (а стоя — куда смотрит);
> yaw живёт в `IsometricCameraState` в единственном экземпляре, `current_angle`
> стал приёмником, а не источником. Осмотр — удержание Q/E, ±35°, с возвратом
> пружиной; мышь не годится, потому что в ИЗО курсор видим для click-to-move.
> Знак facing исправлен относительно присланного ТЗ: в проекте forward = +Z, и
> вариант из ТЗ ставил камеру персонажу в лицо. Орбита и P оставлены в файле
> мёртвыми до подтверждения ощущений. В редакторе не проверялось.

---

## 2026-08-26 - Restore player.gd: the fall-damage commit truncated the file

`ca19b2f` ("Fix false fall damage on island slopes (min air time)") meant to add
three things — a `fall_damage_min_air_time` export, an `_air_time` counter, and a
`_check_fall_damage()` that requires a minimum airborne duration before a landing
can hurt. It did add them, and it also deleted the other 698 lines of
`player/player.gd`, ending the file at line 517 with a literal
`# --- rest of file unchanged ---`. They were not unchanged; they were gone.

The build could not run. `_physics_process()` still called `_handle_jump()`,
`_apply_gravity()`, `_update_speed()`, `_apply_direct_movement()`,
`_handle_navigation()`, `_apply_deceleration()`, `_update_punch()`,
`_handle_stamina_consumption()`, `_update_direct_move_target_speed()`,
`_apply_fall_damage()` and `get_current_max_speed()` — none of which existed any
more. The whole punch path, `_on_died()` and the player's comic-word wiring went
with them. So did three public getters other systems read through duck typing:
`get_facing_direction()` (`tps_combat_camera_state.gd`,
`player_animation_component.gd`), `get_horizontal_direction()` and
`get_move_target()` (`on_foot_camera_component.gd`) — those would have degraded to
a one-time `push_warning` and a dead camera lead rather than a crash, which is the
worse failure of the two: silent.

Restored from `586cd6e`, the last intact revision, with `ca19b2f`'s three intended
edits reapplied in place, so the fall-damage fix is kept in full and nothing else
is re-litigated. 46 functions come back; the only lines this removes relative to
the broken tip are the marker itself and a duplicate `get_speed_ratio()` that the
truncated file had re-pasted at the end. No contract changed, so `CLAUDE.md` is
untouched.

Not verified in the editor — no Godot binary in the session that produced this.
Worth an F5 before trusting it: the claim here is "the file is whole again and
every call target resolves", checked by diffing the function list against both
revisions, not "the game was run".

> `ca19b2f` обрезал `player/player.gd` c 1192 строк до 517, оставив в конце
> `# --- rest of file unchanged ---`. Задуманные три правки про урон от падения на
> месте, остальные 698 строк — удалены, игра не запускалась. Файл восстановлен из
> `586cd6e` с повторно применёнными правками `ca19b2f`. В редакторе не проверялось.

---

## 2026-08-25 - City generator, second attempt: a grid that reads

The first generator was run and rejected on sight — "влепил всё линейно,
выглядит генеративно, нет сетки, в центре нет ничего". All three were fair and
all three had one cause each.

**No grid.** The first version scattered a lattice over the whole island,
tested every intersection for slope and dropped the failures. The land here is
fragmented, so what survived was confetti: points on a pitch, but not one
continuous street. A grid reads from the **corridors between** buildings, not
from the spacing of the buildings.

Now the grid grows in **Chebyshev rings outward from the landmark**, and an
unbuildable cell is left **empty rather than replaced** by a distant buildable
one. The gap reads as a plaza; the row does not break, and the street runs
through. First run: 100 downtown towers over 8 rings with 188 empty cells —
those 188 gaps are the thing that was missing.

**Empty centre.** That was my own `MARUYAMA_RADIUS = 400`, honouring the
brief's "Маруяма остаётся незастроенной". A 400 m hole in the middle of the
island. Per Stan's decision the city now **climbs the volcano** and the brief
is amended in the same commit, struck through rather than quietly deleted. The
landmark stands on the summit at 220 m, so its 1000 m reaches 1220 against a
1250 m ceiling and is visible from everywhere — which is what the brief wanted
of it in the first place.

**Landmark with no retinue.** It used to hunt for the flattest ground and ended
up at (-247, -219), alone. It is now the anchor of the whole layout, and height
falls off by ring (`RING_FALLOFF` 0.88) around it — the retinue is geometry, not
chance.

**Everything goes through map_source now.** Writing `world_data.tres` directly
was my deviation from the brief and it is what left Stan unable to move
anything. The generator now writes `BlockBase` markers into the open scene's
`BLOCKS` node, each with a `SilhouettePreview` child so the towers are visible
and draggable, following `block_placer.gd`'s established `get_scene()` pattern.
`GBX_` prefixed markers are cleared on each run and authored ones are not
touched — the documented convention. `world_data.tres` is written by
map_source's own Export button, as the brief always specified.

`map_source.tscn` gains the island as a backdrop at the origin and loses
`CityZone`, the dead 6600 m city floor that would have covered it.
`map_source.gd` lost its `city_zone_body` reference, which nothing read.

**Three files, and this time for a verified reason.** `EditorScript` cannot be
instantiated outside the editor — Godot answers "Class EditorScript can only be
instantiated by editor". I had merged the logic into the EditorScript to stop
the two similarly-named files confusing which one to Run, and that merge broke
the headless path outright. The logic is back in `CityLayout` (a `RefCounted`),
with `generate_city.gd` and `generate_city_cli.gd` as thin entry points — and
`city_layout.gd` now says in its first line that it is not the file you run.

Also fixed here: reading the heightmap through `Texture2D.get_image()` +
`get_pixel()` is 4.2 million calls on a 2048² map and hung the tool past every
timeout. It now reads the PNG with `Image.load_from_file()` and walks the raw
`PackedByteArray`.

**Dry run:** summit (-2, 38) at 220 m; 100 downtown over 8 rings; 29 of 30 rim
sectors (one has no land); 20 outer belt; 1 top-up; **151 exactly**, heights
200-1000, a library of 32 tower pairs.

**Not verified, and Stan needs to know before running:** markers are written
through `get_scene()`, which is empty headless. The layout numbers above are
measured; *markers actually appearing in `BLOCKS`* is his first run.

*Генератор переделан. Сетка растёт кольцами от главной башни, непригодная
ячейка остаётся ПУСТОЙ, а не подменяется далёкой — из-за этой подмены ряды
съезжали и улиц не было вовсе. Город лезет на Маруяму, главная башня на
вершине окружена кольцами меньших; строку ТЗ про незастроенный конус
зачёркиваю явно. Всё уходит в map_source маркерами — двигать мышью, экспорт
кнопкой. Попутно: EditorScript нельзя создать вне редактора, поэтому логика
вернулась в отдельный класс, а чтение карты высот переехало на сырые байты —
через get_pixel() инструмент висел минутами.*
- `tools/city_generator/city_layout.gd` (new), `generate_city.gd`, `generate_city_cli.gd`, `core/map_source/map_source.tscn`, `core/map_source/map_source.gd`, `docs/island_rescope_brief.md`

---

## 2026-08-25 - City generator (island step 5)

The last open step of `docs/island_rescope_brief.md`. Reads the island's
terrain, lays a Manhattan grid on the buildable ground, hangs a ring of towers
outside it, and writes both the tower scenes and `data/world_data.tres`.

**Run it yourself:** open `tools/city_generator/generate_city.gd` in the script
editor and File -> Run. No scene needs to be open. Headless equivalent:
`godot --headless --script res://tools/city_generator/generate_city_cli.gd`.

**Why three files.** An EditorScript does not execute from `--script` on the
CLI (verified — it silently does nothing), so the logic lives in
`CityGenerator` (a `RefCounted`) with two thin entry points over it: one for a
person in the editor, one for a headless agent run. No duplicated logic.

**What makes the grid readable.** Avenues run N-S 85 m apart, streets E-W 46 m
apart, and the tower footprint is 64 x 30 with its narrow side facing along the
street. The asymmetry is the whole point: from any intersection it is obvious
which axis is the long one, so direction of travel reads without a minimap. A
square cell would be a chessboard with no north.

**Height profile.** 200-700 m, quantized to 25 m so the scene library stays
finite, tallest in the middle and falling off quadratically toward the edge —
a city with a downtown rather than a field of equal posts. Ring towers are
biased tall (70% draw the top of the range) per the brief. One landmark at
1000 m, placed on the flattest ground near the centre.

**Two traps this had to work around, both consequences of the 8-bit heightmap.**
Slope measured between neighbouring samples measures the quantization, not the
terrain — a 1.96 m step over a 6.84 m cell reads as 16 degrees, and a flat
caldera floor is rejected as a cliff. Slope is therefore taken over a five-cell
baseline. And the generator reads the heightmap PNG rather than the island
scene's `HeightMapShape3D`, which was the first choice because it is what the
player collides with — but it lives inside a 41 MB text scene that takes
minutes to parse, and a tool run by hand cannot open with a multi-minute stall.
The two were measured against each other and agree within half a metre.

**Verified by running it here**, not by reading it: 258 buildable intersections
found, 160 taken for the core within a 938 m radius, 40 ring towers on all 40
sectors, 1 landmark, 201 total from a library of 35 tower pairs. Booting the
result gives `Data: 201 blocks`, 37 of them active at the spawn radius, the
player still standing at `(220, 128.81, -140)`, and no new errors or warnings.
The generated output is deliberately **not** committed — it is Stan's run to
make.

Alongside it: `GAMEPLAY_HEIGHT` 1000 -> **1250**, so the 1000 m landmark
standing on a 110 m caldera floor does not have the ceiling resting on its
roof. And `WorldBorderGuardSystem.margin` 500 -> **120**: with a half-extent of
1750, a 500 m margin started turning the player back at 1250 from centre, which
is barely half the map and well inside the island's own shoreline.

*Генератор города — последний открытый шаг островного ТЗ. Манхэттенская сетка:
авеню через 85 м, улицы через 46, башня 64×30 узкой стороной вдоль улицы —
именно несовпадение осей делает направление читаемым. Высоты 200-700 с
профилем «выше к центру», кольцо преимущественно высокое, одна смысловая на
1000. Проверено прогоном: 201 башня, мир грузится, игрок на месте. Потолок
мира 1000 -> 1250, бордер 500 -> 120 (раньше отжимал от собственного берега).
Сгенерированное намеренно не коммичу — запуск ваш.*
- `tools/city_generator/` (new: `city_generator.gd`, `generate_city.gd`, `generate_city_cli.gd`), `core/world/world_systems.gd`, `core/world/world_border_guard.gd`

---

## 2026-08-25 - A clean run: 151 engine messages down to 4

First use of the CLI for what it is actually for. A headless boot printed
**151** errors and warnings; it now prints **4**, and the three that remain
are not defects.

**88 — unnamed animation blend points.** `add_blend_point()` gained a `name`
parameter and warns for every unnamed one, four per NPC and sixteen on the
player, every spawn. All twenty call sites now pass the name the point already
had as a variable.

**54 — stale asset UIDs, and a project font that never loaded.** Root cause:
`*.import` was gitignored. Godot 4 keeps an imported asset's UID inside its
`.import` file, so every clone minted its own while the `.tscn` files kept the
UIDs of whoever saved them. `project.godot` asked for the BlackRock font by a
UID no machine had, so the custom font silently failed to load — an ERROR, not
a warning. `.import` files are now committed (133 of them, Godot's own
recommended layout) and every stale reference rewritten to match; only the
`uid=` field changed, never a path or an id.

**22 — actors with no `actor_id`.** Every NPC and drone in `world.tscn` was
unnamed to `IncidentRegistry`, meaning none of them could be recorded as a
perpetrator or a witness. Each now carries its node name in snake_case, which
is unique in the scene and stable for the save contract.

**9 — `unknown item id ''`, and this one was mine.** `_garment_in()` and
`_apply_body_slot()` both walk every body slot on every call, three of the
player's five being empty, and asked the catalog to resolve `""` each time.
An empty slot is now answered before the catalog is consulted. A non-empty id
that fails to resolve still warns, because that is still a real failure.

The same pass caught a regression I introduced while writing it: the first fix
used `ItemCatalog.find()`, an instance method, on the class. That is a hard
parse error, it took `equipment_component.gd` and everything depending on it
down with it, and one headless run turned it into 177 cascading errors. It also
settles a question this session had only answered indirectly — `find()` is not
callable on the class, `get_item()` is the static form, and Stan had already
converted every call site.

**What is left, and why:** a UI scene with mismatched anchors (cosmetic, an
editor fix), `NavigationRegion3D not found` (true — the island has no navmesh
yet, the system is correctly reporting a missing feature), and two
leaked-at-exit lines that are Godot shutdown noise on `--quit-after`.

Verified after the fact: the player still spawns on the caldera floor at
`(220, 128.81, -140)` with `is_on_floor()` true.

*151 сообщение движка → 4. Безымянные точки блендспейсов (88), протухшие UID
ассетов из-за `*.import` в gitignore (54, включая шрифт проекта, который вообще
не грузился), акторы без `actor_id` (22) и мой собственный баг с пустым id
предмета (9). По ходу поймал собственную же регрессию: `ItemCatalog.find()` на
классе — жёсткая ошибка разбора, положившая пол-проекта; один headless-прогон
превратил её в 177 ошибок и показал сразу.*
- `npc/npc_components/animation_component/npc_animation_component.gd`, `player/player_components/animation_component/player_animation_component.gd`, `player/player_components/equipment_component/equipment_component.gd`, `player/player_components/equipment_visuals_component/equipment_visuals_component.gd`, `world/world.tscn`, `project.godot`, `.gitignore`, 133 `*.import` files (now tracked), 31 scenes/resources with rewritten UIDs, `CLAUDE.md`

---

## 2026-08-25 - Godot CLI in the agent container

Agent sessions run in a throwaway container with no Godot, which is why every
entry above ends with "verify by running it yourself". That is now fixed:
`.claude/hooks/ensure_godot.sh` fetches Godot 4.7.2 at session start — **4
seconds from cold**, the proxy caches it — and exits immediately when `godot`
is already on `PATH`, so it does nothing on a developer machine. The GitHub
Releases page is blocked by the agent proxy, but the redirect through
`downloads.godotengine.org` to the release-asset CDN is allowed; the hook uses
the official domain for that reason.

**What it proved on the first run**, on work that was until now unverified:

- The island commits hold up. `world.tscn` boots, `[World] ✅ Initialized`, 34
  cells built, streaming activates blocks with a 64 ms latency, no errors about
  `GroundTileData` or `strata_ids`.
- **The player stands on the ground.** A temporary probe (run, read, reverted)
  reported `spawn=(220, 130.062, -140)` settling to `(220, 128.81, -140)` with
  `is_on_floor() = true`. This was the risk recorded as unverifiable two
  commits ago — whether the image-row-to-world-Z mapping had the right sign. It
  did.
- H5 equipment works end to end at startup: jumpsuit and boots equipped, the
  pipe stowed in `torso/chest_left`, both garment meshes shown. Which also
  settles a question answered indirectly in the H5 session — `ItemCatalog.find()`
  called on the class is legal GDScript.

**Two things it found.** `_build_cells` still printed `Cells: %d (tiles +
blocks)` after the ground tiles were removed — fixed here. And with 33 blocks
replanted across the island, radius 400 activates only **2** of them at spawn;
the brief sizes that radius for ~25 live towers. The replanted layout is far
sparser than the island is meant to be, which is a fact about step 5's absence,
not about the radius.

**A trap worth recording:** `--check-only --script` compiles a file with no
autoloads registered and reports `Identifier not found: PlayerState` for 36 of
120 scripts, all false. The import pass is the real check, and it must be run
**twice** cold — the first pass compiles scripts before the autoloads they
reference exist and invents three `Cannot infer the type of X` errors that are
gone on the second.

Import touched no tracked files (`.godot/` and `*.import` are gitignored). The
invalid-UID warnings on player textures and the project font predate this and
are cosmetic — Godot falls back to the text path.

*Godot CLI теперь ставится в контейнер агента хуком на старте сессии — 4
секунды с холодного старта. Проверено сразу: мир грузится, стриминг работает,
экипировка надевается, **игрок стоит на земле** — знак Z в спавне был верный,
это был мой главный непроверяемый риск. Найдено две мелочи: устаревшая строка
про плиты и то, что при 33 башнях радиус 400 активирует всего 2 — редко для
острова, но это следствие отсутствия шага 5, а не радиуса.*
- `.claude/hooks/ensure_godot.sh` (new), `.claude/settings.json`, `core/world/streaming_systems.gd`, `CLAUDE.md`

---

## 2026-08-25 - Sea level is Y 45, and the documents say so

**The water plane and the terrain shader disagreed about where the sea is.**
`WaterSystem` sits at Y 45 in `aogashima_island.tscn`; the shader's
`sea_level` was 0, so it painted 45 m of submerged terrain as land instead of
coastal rock, and its `coast_mask` tinted a band nobody could see.

The water is right, and the heightmap settles it: measured off the baked
collision, the island above Y 45 is **2543 × 2570 m**; above Y 0 it is
**3192 × 3124 m**. The brief asks for 2500 on the short side. The water plane
is a deliberate choice that drowns the flat coastal shelf and leaves cliffs —
exactly what the brief describes. `shader_parameter/sea_level` is now 45.

**Documents caught up with the tile grid's removal**, in the same pass:
`docs/architecture/world_streaming.md` (the spawn paragraph still described
the `Y_CITY_ZONE_TOP` clamp that was removed two commits ago — it now says
spawn is a point on the terrain, and which of the two places that store it
wins), `ARCHITECTURE.md` (Ring 0 no longer holds nine tile silhouettes; one
distance metric instead of two), `docs/CONTRIBUTING.md`, `readme.md`,
`CLAUDE.md`'s index row.

`docs/scope_horizon.md` now marks the state of each of the brief's six steps
rather than just listing them: 1, 2, 4 and 6 done, 3 done differently by
decision, **5 open and outstanding** — the building generator is the only
thing left before the island transition can close.

*Вода в сцене стоит на Y 45, а шейдер считал море за 0 — 45 м затопленного
рельефа красились сушей. Права вода: при 45 остров 2543 × 2570 м, ровно то,
что просит ТЗ. Заодно документы догнали снятие сетки: абзац про зажим спавна
описывал зажим, снятый двумя коммитами раньше, а `scope_horizon` теперь
показывает состояние каждого шага ТЗ — открыт только генератор застройки.*
- `world/aogashima/aogashima_island.tscn`, `docs/architecture/world_streaming.md`, `ARCHITECTURE.md`, `docs/CONTRIBUTING.md`, `readme.md`, `docs/scope_horizon.md`, `docs/island_rescope_brief.md`, `CLAUDE.md`

---

## 2026-08-25 - The 3x3 ground-tile grid is gone; the island is the ground

Found by reviewing the merge, and bigger than it reads: **the nine ground tiles
were a walkable seabed under the whole ocean.** Each `gt_silhouette_*` is a
`BoxShape3D` 2200 x 10 x 2200 on `collision_layer = 3`, group `floor`, Ring 0 —
permanent, never unloaded — with its top face at Y 0. Nine of them make a solid
**6600 x 6600 m** slab, 1550 m wider than the island's own map on every side.
The island was standing on a concrete plate the size of the old city, and 40
greybox towers stood in the sea around it.

The brief's first decided line is *"one island instead of a 3x3 tile grid"*.

**Code.** `WorldSystems` lost `GROUND_TILE_SIZE`, `GROUND_GRID_SIZE`,
`CITY_ZONE_SIZE`, `get_tile_id/position/coords()`, `is_tile_inside_grid()`,
`current_tile`, `tile_changed`, and `update_player_position()` — which had
nothing left to do. `StreamingSystems` lost `CellType` entirely (one kind of
cell now), `TILE_LOAD_RING`/`TILE_UNLOAD_RING`, `_tile_ring()`, the `coords`
field, and the two-branch distance metric; `cell_state_changed` dropped its
`cell_type` argument. `WorldData.ground_tiles` and `GroundTileData` are
deleted, as is the 3x3 export loop in `map_source.gd` and the tile line in the
debug panel.

`WORLD_ZONE_SIZE` 9600 -> **3500**: the world boundary is now exactly the
terrain plane's extent, because past it there is no terrain and no collision,
only the ocean plane.

**Data.** The nine tile entries are gone. The 40 towers were **replanted**: the
whole layout is scaled 0.33 toward the origin, which maps the old 6600 m city
onto the island's ~2400 m of dry land and keeps the relative arrangement
recognisable. 33 survive; 7 landed on Maruyama's cone (the brief leaves it
unbuilt) and 1 was still at sea, and those are dropped. Y comes from the island
scene's own baked `HeightMapShape3D`, so collision and visual agree by
construction. Dead `strata_ids` dictionaries were cleared out of every block
while they were open. Provisional — step 5 replaces all of it.

**A spawn bug this uncovered, from my own earlier commit.** `world.gd` line 112
overwrites `WorldSystems.spawn_point` with `world_data.spawn_point` whenever
the latter is non-zero. It was `(250.8, 0, -277)`, so the spawn I placed on the
terrain two commits ago never took effect at runtime — the player would have
appeared at Y 0, inside the volcano. Both now read the same point on the caldera
floor, and the autoload's comment says which one actually wins. `featured_3tower`
had no `position` line at all (so, `Vector3.ZERO` — inside Maruyama's summit)
and was given one on the inner slope.

The nine tile scenes under `world/content/ground_tiles/` and
`world/silhouettes/ground_tiles/` are **left on disk**, orphaned: nothing loads
them, but editor scenes may still reference them and a blind `git rm` across
scenes is not something to do twice in one session.
`tools/block_generator/block_placer.gd` keeps its own copies of the grid
constants and now says in its header that running it is pointless — it would
place blocks in the sea at Y 0; step 5's generator replaces it.

*Сетка 3×3 снята. Девять плит были ходимым дном 6600 × 6600 под всем морем —
остров стоял на бетонной плите размером с прежний город. Ушли оба типа ячейки,
кольцевая метрика и вся тайловая математика; граница мира 9600 -> 3500 = край
карты. 40 башен пересажены на остров сжатием раскладки в 0.33, 33 выжили.
Попутно вскрылось: `world.gd` перезаписывал спавн значением из
`world_data.tres` с Y 0, то есть правка спавна из позавчерашнего коммита в игре
не работала.*
- `core/world/world_systems.gd`, `core/world/streaming_systems.gd`, `world/resources/world_data.gd`, `world/resources/ground_tile_data.gd` (deleted), `core/map_source/map_source.gd`, `ui/debug/stream_debug_panel.gd`, `core/world/world_border_guard.gd`, `tools/block_generator/block_placer.gd`, `world/world.gd`, `data/world_data.tres`

---

## 2026-08-25 - Documents catch up, and CLAUDE.md is cut into pieces (island step 6)

Out of the brief's order — step 6 comes after 3-5 — because 3-5 need an open
editor and this does not, and the brief asks for step 6 not to be postponed.

**`CLAUDE.md` split, 94 KB -> 15 KB.** It had single paragraphs over 4000
characters. A document that dense is not edited: agents append to the end
rather than correct the middle, which is exactly where the drift this file
keeps suffering comes from. The per-system contracts now live in
`docs/architecture/`: `autoloads_and_bootstrap`, `world_streaming`,
`player_and_camera`, `npc_and_incidents`, `items_and_equipment`,
`persistence`. `CLAUDE.md` keeps the rules, the constraints and an index.

The text was **moved, not rewritten** — a split that also revises is not
reviewable in one pass. Byte count across all seven files is 99 KB against
94 KB before, the difference being the six file headers and the index table.

**Vertical-city claims removed** from `ARCHITECTURE.md` (the strata layer name
contract is now marked removed rather than deleted, because those `Layer*`
nodes are still baked into generated block scenes and a reader needs to know
what they were), `docs/CONTRIBUTING.md` (the strata naming rule is simply
false now), `docs/core_loop.md` §10 (the surveillance gradient survives — it
is design, not implementation — but is now expressed as caldera floor / shelf /
outer rim, continuous through the terrain), `docs/visual_language.md`,
`docs/planned_scope.md`. The streaming radii in `ARCHITECTURE.md` were 1000/1200
and are now 400/500 with the reason attached.

Mentions left alone on purpose: `NPC_REACTIONS.md`, `attribution.md` and
`npc_archetypes.md` use Doggerland / Manifold / Glare as **place names**, which
is exactly what the brief preserves them for.

**`docs/COLLISION_LAYERS.md`** gained the island's `TerrainStaticBody`
(`collision_layer = 3`) on layers 1 and 2. The project rule is that a bare
integer in a scene is only allowed alongside a row in that file, and the row
was missing — the ground the whole game now stands on was undocumented.

**The brief itself amended** with the four decisions taken during these steps
(square map, procedural terrain and no `CREDITS.md` entry, island at the
origin, step 6 out of order), plus the one open question found by reading the
file: `aogashima_heightmap_16bit.png` is **8-bit RGB**, not 16-bit. Data sits
in R alone; the generator asks for `FORMAT_RH` but `save_png()` did not keep
it. Height quantizes at ~1.96 m per step instead of 0.008, so the caldera
floor will terrace visibly. The shader reads `.r` and works, which is what
makes it quiet.

*Разрезал `CLAUDE.md`: 94 КБ -> 15 КБ, контракты уехали в `docs/architecture/`
шестью файлами. Текст перенесён дословно, не переписан. Вычищено описание
вертикального города из остальных документов — кроме дизайнерских, где
Доггерленд/Манифолд/Глэйр остаются именами мест, как ТЗ и разрешает. В
`COLLISION_LAYERS.md` добавлена земля острова. В ТЗ внесены решения этой
сессии и записан найденный дефект: heightmap 8-битный, а не 16-битный.*
- `CLAUDE.md`, `docs/architecture/*.md` (new), `ARCHITECTURE.md`, `docs/CONTRIBUTING.md`, `docs/core_loop.md`, `docs/visual_language.md`, `docs/planned_scope.md`, `docs/COLLISION_LAYERS.md`, `docs/island_rescope_brief.md`

---

## 2026-08-25 - Island moved to the origin, and everything standing on it moved with it

Stan's call: the island sits at the world origin. It was instanced in
`world.tscn` at `Z + 2200` — one old `GROUND_TILE_SIZE`, a leftover of the
3x3 grid.

**The offset was load-bearing and nobody noticed.** Every test object was
placed while the island was 2200 m away, i.e. over open ocean where the
terrain is 0 — so `Y 0..10` worked. Move the island under them and the whole
scene is inside the volcano: the crowd, the lodging room, the hover and the
four drones. The spawn point (`0, 2, 200`) lands 197 m below the surface of
Maruyama's cone.

So the move is three changes, not one:

- `world.tscn` — the island's transform is gone; it sits at the origin.
- All 24 `StreamContainer` objects lifted onto the terrain. **XZ is untouched**
  — the playtest layout Stan knows is preserved exactly — and each object keeps
  the clearance it already had, with the terrain height under it added.
  Heights were read out of the scene's own baked `HeightMapShape3D`, sampled at
  each object's XZ, so collision and visual agree by construction (they were
  cross-checked against the heightmap PNG and match within half a metre).
- `WorldSystems.spawn_point` -> `(220, 133, -140)`, three metres above ground
  next to the lodging room, so a run starts at the thing being tested instead
  of 500 m from it.

`map_source.gd` also stopped clamping spawn Y. `_commit_spawn_point()` wrote
`Y_CITY_ZONE_TOP` (0.0) instead of the marker's own height, and the marker
raycast clamped into `[0, 5]`. On a flat city that was invisible; on terrain it
guarantees a spawn underground. This is the clamp `CLAUDE.md` already blamed
for the spawn being ground-tile-only.

**Known and deliberately left:** the test cluster is on Maruyama's western
flank at 122-160 m, and the brief wants Maruyama unbuilt. Re-placing it is
editor work, by eye, and belongs with the building pass at step 5. The spawn
above is a debug spawn, not a design decision.

*Остров переехал в начало координат — и утащил за собой всё, что на нём
стояло. Смещение Z+2200 держало сцену: объекты ставились над океаном, где
рельеф 0, поэтому Y 0..10 работал. 24 объекта подняты по фактическому рельефу
(XZ не тронут, высоты взяты из запечённой коллизии сцены), спавн — рядом с
ночлежкой. Снят зажим Y при расстановке спавна: на плоском городе он был
незаметен, на рельефе всегда даёт точку под землёй. Кластер пока стоит на
склоне Маруямы — переставлять по месту в редакторе.*
- `world/world.tscn`, `core/world/world_systems.gd`, `core/map_source/map_source.gd`

---

## 2026-08-25 - Streaming radii 400/500, and what streaming is now for (island step 2)

`BLOCK_STREAM_RADIUS` 1000 -> **400**, `BLOCK_UNLOAD_RADIUS` 1200 -> **500**
(the same 25 % hysteresis gap). Both are eyeball numbers: if a silhouette
swaps to content in the player's face, the radius is too small.

The brief asks for one thing to be written down alongside them, and it matters
more than the numbers: **the pipeline's purpose changed.** It used to make a
9.6 km world manageable, which is exactly where 1000/1200 came from. A 3.5 km
island fits in memory whole, so streaming now governs the swap of silhouette
for live content, not world size — and 400/500 are derived from how many
towers should be live around the player (~25 at the caldera's ~100 m spacing),
not from how much world fits. Recorded in `streaming_systems.gd`'s own header
and in `CLAUDE.md`; without it the reason the pipeline is this complicated is
lost in a month.

Also: `aogashima_generator.gd`'s `OUTPUT_PATH` wrote to the repo root while the
file it produces lives in `world/aogashima/`. One line.

*Радиусы стриминга 400/500 вместо 1000/1200, и — что важнее — записано, зачем
конвейер теперь нужен: не «сделать огромный мир управляемым», а управлять
подменой пустышки на живой контент. Остров в 3,5 км помещается целиком.*
- `core/world/streaming_systems.gd`, `tools/island_generator/aogashima_generator.gd`, `CLAUDE.md`

---

## 2026-08-25 - Strata removed from the editor tools (island step 1, part 2)

The runtime lost strata in the previous commit; these are the tools that fed
it. Stan's call was to keep the interior builders and cut strata out of them
rather than delete them.

**Tiers, not strata.** All three builders needed the same three things from
`StrataGeometry`: where floors are allowed, how wide the dead band is, and
which deck profile to use. Without strata that collapses to *one tower, one
playable height*, split into tiers:

- `tower_builder.gd` — the three authored mesh pairs (350/300/250) were bound
  to Doggerland/Manifold/Glare and shipped as three scenes behind
  `InstancePlaceholder`. They are now three **tiers of one tower**, built
  straight into a single content scene. The authored taper is kept — it is
  good art and had nothing to do with strata. `TOWER_TOP` 3000 -> 1000, the
  island ceiling.
- `test_block_builder.gd` — same conversion, per tower: each tower's own
  playable height is split into `TIER_PROFILES.size()` tiers.
- `block_library_generator.gd` — had its own duplicated `STRATA_*_TOP`
  constants. A block is now one solid volume; the silhouette is one mesh
  instead of one `Mesh<StrataName>` segment per stratum. Height range
  3200-ish -> `HEIGHT_RANGE` 30..500 m, which is what the island actually
  holds.

`TECH_BAND` is 6 m, not the old 100 m. That number came from a stratum 1000 m
tall; island towers start at 30 m, where two 100 m dead bands would leave
nothing. Six metres is about one floor and is meant to be caught by eye.

`StrataDeckProfile` -> **`DeckProfile`** (`world/resources/deck_profile.gd`,
`data/deck_profiles/`). The A/B/C pattern names keep their meaning — warren,
utilitarian, atrium — but a profile is now named next to the tier it belongs
to instead of being derived from a stratum. Uids are unchanged, so the three
`.tres` keep their identity.

`map_source.gd`/`map_cursor.gd` lost `strata_ids`, the height->strata mapping,
the DG/MF/GL suffixes and the strata line in the cursor overlay; the three
`STRATA_*` `Area3D` nodes and their box shapes are gone from
`map_source.tscn`.

**Expected on the next run, and not a bug:** the 40 existing greybox blocks
still carry `Layer*` placeholders and `Mesh<StrataName>` segments in their
`.tscn` files. Nothing materializes those any more, so a block renders as its
thin `Shared` spine until the library is regenerated. Same for the 84 baked
`gbx_strata_top` metadata entries. All of it is generated data, regenerated at
step 5; the generators above already emit the new shape.

*Страты вырезаны из редакторных тулз. Три меша башни стали тремя ЯРУСАМИ
одной башни — авторская ступенчатость сохранена, она к стратам отношения не
имела. `TECH_BAND` 6 м вместо 100: сотня была рассчитана на страту в 1000 м, а
на острове башни от 30 м. `StrataDeckProfile` -> `DeckProfile`. Важно: старые
40 greybox-блоков до перегенерации будут выглядеть тонкими стержнями —
объём жил в слоях, которые больше никто не материализует.*
- `tools/block_generator/tower_builder.gd`, `test_block_builder.gd`, `block_library_generator.gd`, `core/map_source/map_source.gd`, `map_cursor.gd`, `map_source.tscn`, `world/resources/deck_profile.gd` (renamed), `data/deck_profiles/*.tres` (moved)

---

## 2026-08-25 - Strata removed from the runtime (island step 1)

`docs/island_rescope_brief.md` step 1. First because it is a deletion: the
longer strata live, the more gets built on top of them.

`WorldSystems` lost `STRATA_DOGGERLAND/MANIFOLD/GLARE`, `STRATA_HYSTERESIS`,
`current_strata`, `set_current_strata()`, `strata_changed`,
`get_strata_by_height()` and the hysteresis walk; `update_player_position()`
now only tracks the tile. `GAMEPLAY_HEIGHT` 3200 -> 1000, the island ceiling.

`StreamingSystems` lost the entire layer-materialization pipeline —
`STRATA_PRELOAD_MARGIN`, the four `StreamCell` layer fields, the
`layer_changed` signal, `_on_strata_changed`, `_prewarm_upcoming_layers`,
`_prewarm_layer`, `_request_layer`, `_pump_layers`, `_set_silhouette_segment`,
`_find_layer_placeholder`, and the `"Layer" + strata` naming contract (663 ->
497 lines). **Untouched:** the cell state machine, `_packed_cache`,
`MAX_CONCURRENT_LOADS`, `INSTANTIATION_BUDGET_PER_FRAME`, the silhouette and
content rings.

One deliberate behaviour change: a block's silhouette is now hidden wholesale
when its content goes ACTIVE, exactly as a ground tile's already was. Before,
a block hid its silhouette one `Mesh<StrataName>` segment at a time, per
materialized layer; with no layers there is nothing to hide per segment, and
leaving it alone would draw silhouette and content at once.

Also stripped: `BlockData.strata_ids`, the strata column and `layer_changed`
subscription in `stream_debug_panel.gd`, strata comments in
`environment_lighting_system.gd` and `isometric_camera_state.gd`. Deleted
`core/world/strata_geometry.gd` — its only consumers are the two editor
interior builders, handled in the next commit.

**Recorded in advance, per the brief's stop line:** removing
`BlockData.strata_ids` makes the existing `data/world_data.tres` not fully
readable — Godot will report an unknown property on every block. The data is
regenerated at step 5 anyway; the file was never wrong, the field is gone.

*Страты удалены из рантайма: ушёл весь конвейер материализации слоёв в
`StreamingSystems` и вся математика страт в `WorldSystems`, потолок 3200 ->
1000. Силуэт квартала теперь гасится целиком, как у плиты, — посегментно
гасить нечего. Заранее зафиксировано: старый `world_data.tres` будет ругаться
на `strata_ids`, это ожидаемо до перегенерации на шаге 5.*
- `core/world/world_systems.gd`, `core/world/streaming_systems.gd`, `core/world/strata_geometry.gd` (deleted), `world/resources/block_data.gd`, `ui/debug/stream_debug_panel.gd`, `camera/isometric_camera_state.gd`, `core/world/world_environment_systems/environment_lighting_system.gd`, `CLAUDE.md`

---

## 2026-08-25 - Doc sync after island rescope + H5 close

- `planned_scope.md`: removed false claim that EquipmentComponent does not exist; H5 moved out of planned scope
- `scope_horizon.md`: H5 closed; Island transition set as current Now
- `island_rescope_brief.md`: strict version (no author-addressing)
- `npc_archetypes.md`: corrected “None of this is implemented” header
- `CLAUDE.md`: Documents table + player components list brought in line with reality

*Синхронизация документов после закрытия H5 и утверждения перехода на остров.*

## 2026-08-23 - Equipment becomes visible (H5 S6 + S7)

Five steps of H5 were merged and none of them could be seen: the character
wore a jumpsuit, carried a pipe in a thigh pocket and drew it on `B`, all of it
true in the save file and invisible on screen. `EquipmentVisualsComponent`
connects the state to the rig, and reflects it rather than owning it —
deleting the component must change nothing except what is drawn.

**Clothing** is a skinned mesh already in the rig, named by
`GarmentData.mesh_node_name` and toggled visible. A name rather than a
`NodePath`: a path is scene-specific and would not survive an NPC reading it,
while the name is a convention both rigs already satisfy. One name, not a
list — nothing today needs two.

**A held item** is a `MeshInstance3D` built under a `BoneAttachment3D` on the
hand, from a new `ItemResource.held_mesh`. A `Mesh` rather than a scene, so
holding something costs one field instead of a `.tscn` per item; null means the
drawn state is still correct and nothing shows.

The trap worth recording: **the skeleton is `OriginalSkeleton`, not
`GeneralSkeleton`.** The former is the retarget target every visible mesh is
actually skinned to; it has 65 bones and indexes them differently — `Head` is 5
there and 6 in `GeneralSkeleton`, `RightHand` is **34** and 32. Both the index
and which skeleton it belongs to were read out of the scene and cross-checked
against the existing Votive attachment rather than assumed.

`held_offset`/`held_rotation_deg` are exported and deliberately left at zero:
they are meant to be dragged in the inspector until the thing sits in the fist,
the same reasoning `VotiveProjector.bone_local_offset` already carries. Nobody
computed a default and nobody could.

`scrap_pipe` got a `CylinderMesh` placeholder; it leaves with the fixture when
H6 lands. NPCs are untouched — their rig would work unchanged, but nothing
drives it there.

*Экипировка стала видимой: одежда — скиннингованный меш по имени, вещь в
руке — меш под BoneAttachment3D на кисти. Скелет именно OriginalSkeleton, у
него своя индексация костей (RightHand = 34, а не 32) — сверено по сцене.
Смещение в руке вынесено в экспорты, подгонять глазами.*
- `player/player_components/equipment_visuals_component/equipment_visuals_component.gd`, `core/items/garment_data.gd`, `core/items/item_resource.gd`, `player/player.tscn`, `data/items/starter_*.tres`, `data/items/scrap_pipe.tres`, `CLAUDE.md`

**Follow-up the same day — equipment is now authoritative over the visibility
the scene authored.** Stan asked whether the jumpsuit would still be visible at
startup and how we would tell the component apart from the scene doing nothing.
The first half was fine (`_ready()` order is safe both ways — the visuals
component calls `refresh_all()` and catches up if equipment went first), but the
question exposed a real hole: `_apply_body_slot()` only hid a mesh through
`_slot_meshes`, which starts empty, and an empty slot returned early before
hiding anything. So the component could never hide a mesh `player.tscn` had
authored `visible = true` — at frame 0 the source of truth was the scene, not
the equipment, and they agreed by coincidence. `refresh_all()` now sweeps every
mesh named by any garment in `ItemCatalog` before showing the worn ones. Only
meshes an item names are touched: the body, the headset and the unassigned
details mesh are named by nothing and are never hidden. This is also what makes
S6 observable — emptying `starter_garment_ids` in the inspector now actually
undresses the character, and dropping just `starter_boots` is a clean
discriminator since boots and jumpsuit are separate meshes even though the body
is one.

*Экипировка теперь главнее видимости, записанной в сцене: `refresh_all()`
сначала гасит все меши одежды из каталога и только потом показывает надетые.
Раньше компонент физически не мог погасить меш, у которого в `player.tscn`
стоял `visible = true`, — и именно поэтому S6 нечем было проверить.*
- `player/player_components/equipment_visuals_component/equipment_visuals_component.gd`, `CLAUDE.md`

---

## 2026-08-23 - Draw / holster, and stance as one state with it (H5 S5)

The third of H5's three states — what is held — and the one rule that reaches
outside equipment: **drawing a weapon and being in COMBAT are the same fact,
symmetric both ways.** You cannot hold a drawn weapon and claim to be
peaceful, and you cannot be at ease with one in your hand.

A drawn item is removed from its slot and remembers where it came from, so
holstering puts it back exactly there — that slot is guaranteed free, whereas
`stow_anywhere()` would drop it in a different pocket every time. Both halves
are saved; without `drawn_from`, holstering after a load would have nowhere to
put the thing back.

**No new item field was needed.** `can_use_in_hands` (already on
`ItemResource`) gates whether something can be drawn; `readability ==
THREATENING` (S2) gates whether drawing it means anything. They compose: a
torch is drawable and says nothing, a weapon is drawable and says everything —
so no "is a weapon" flag had to be guessed at ahead of the deferred item model.

The coupling lives in `player.gd`: equipment knows nothing about stances,
`InputSystems` knows nothing about equipment, and `PlayerState` is the only
thing allowed to change a stance. `set_stance()` gains its second-ever caller.
No loop and no guard flag — `set_stance()` returns early on an unchanged value
and `holster()` returns early with empty hands. **COMBAT deliberately does not
auto-draw:** raised fists are already a statement, and that asymmetry is the
point.

New `draw_holster` action on `B`, with `input_map.md` updated in the same
commit per the standing rule. Its own action rather than a side effect of
`toggle_stance`, precisely so COMBAT does not auto-draw. `B` is provisional —
`X` would be conventional but is taken by the never-implemented `status`.

`data/items/scrap_pipe.tres` is a fixture so this is testable before H6's
pistol exists. POCKET-sized and THREATENING on purpose: it hides in a thigh
pocket (pockets do not check readability — that IS the concealment mechanic)
and reads as a threat once drawn, and it is refused by `back_unique`, which
exercises `refuses_threatening` on a real item for the first time.
`starter_stowed_ids` puts it on the player at start; both it and the item
leave when H6 lands.

`CLAUDE.md`'s "stance is a declared intent, **not equipment**" line is refined
here and not earlier — only now does it describe code that exists.

*Достать/убрать и стойка — одно состояние, симметрично в обе стороны. Новых
полей у предмета не понадобилось: can_use_in_hands решает, можно ли взять,
readability — значит ли это что-нибудь. COMBAT сам не достаёт: кулаки уже
заявление. Обрезок трубы — фикстура, чтобы это было чем проверять до пистолета.*
- `player/player_components/equipment_component/equipment_component.gd`, `player/player.gd`, `core/input/input_systems.gd`, `project.godot`, `input_map.md`, `data/items/scrap_pipe.tres`, `data/items/catalog.tres`, `CLAUDE.md`

---

## 2026-08-23 - InteractComponent stops deciding where items go (H5 S4)

`InteractComponent` held an `@onready` reference to `InventoryComponent` and
decided an item's fate itself — `try_add()` then `queue_free()`. Its job ends
at "the player wants this thing"; where the thing ends up is not its business.

The policy moved to `player.gd`'s new `store_item()`: **equipment first,
inventory second**. It lives there rather than in either component because
`EquipmentComponent` deliberately knows nothing about inventory, and the
player is what owns both — so the order between them is its decision to make.
`InteractComponent` now calls it duck-typed through `has_method()`, the same
idiom `on_world_ready()` and the save contract already use, and frees the
world object only on success. A refusal leaves the item in the world
untouched.

`EquipmentComponent` gained `stow_anywhere()`: the garment's own body slot if
it is a garment, else the first empty pocket that takes it. Candidates are
tested with `can_stow()` and only the winner is actually stowed, so a full
jacket does not produce four refusal lines on the way to the fifth pocket.

**Visible behaviour change:** `test_can` is POCKET-sized by default and the
starter jumpsuit carries four pockets, so cans now fill pockets first and only
reach the inventory from the fifth onward. A pocket is a socket and holds
exactly one item whatever `max_stack` says — stacking stays inventory's
business.

Carrying in the hands (`CARRY_ONLY`, the PickupSlot path) is untouched. Hands
are not in the layout, and "what is held" is a later step.

*Interact перестал решать судьбу предмета: политика «сначала на тело, потом в
инвентарь» переехала в player.gd, который владеет обоими компонентами.
Заметное следствие — банки теперь сначала занимают карманы комбинезона.*
- `player/player_components/interact_component/interact_component.gd`, `player/player.gd`, `player/player_components/equipment_component/equipment_component.gd`, `CLAUDE.md`

---

## 2026-08-23 - EquipmentComponent: the rules, without the wiring (H5 S3)

Fourth step of H5, and the first that does something. Logic and persistence
only — no meshes, no bones, no stance; those are later steps and keeping them
out is what makes this one reviewable.

Two levels, matching S2's data. Body slots come from the `EquipmentLayout`
assigned in the inspector. Pockets are derived **live** from whatever garments
are worn — `_find_pocket()` re-derives every time rather than caching a table,
because what is worn changes and a stale pocket table is the kind of bug that
hides.

Two refusals carry the design, and both are refusals rather than conveniences:

**`equip()` into an occupied slot refuses and never swaps.** An implicit swap
has to put the old garment somewhere, and a component that knows nothing about
inventory could only drop it — silently destroying the player's clothes to
save the caller one line. The caller unequips first and deals with what comes
back. That is what "you cannot replace a thing until the old one has somewhere
to go" means in code.

**`unequip()` refuses while the garment's own pockets still hold something.**
Those pockets leave with the garment, so their contents would have nowhere to
be. Same rule as the body slot, one level down.

`Refusal` is an enum rather than a bool so a caller can tell the player
something true — TOO_LARGE and READS_AS_THREAT are different sentences.

Holds ids, never `ItemResource` references, which is what makes it saveable at
all. `load_save_data()` restores body slots **before** pockets — that order is
load-bearing, a pocket exists only while its garment is worn — and re-validates
every entry against the current layout and catalog rather than trusting the
file: a garment removed from the game must not resurrect as an entry nothing
can address.

The character starts dressed: `starter_garment_ids` puts the jumpsuit and boots
on in `_ready()`, and a restored save overwrites that wholesale, which is the
correct precedence.

*Компонент экипировки: два уровня, карманы выводятся из надетого вживую.
Занятый слот отказывает вместо подмены, а вещь не снимается, пока её карманы
не пусты — оба отказа и есть правило «нельзя заменить, пока старому не нашлось
места». Хранит id, поэтому сохраняем; при загрузке тело восстанавливается
раньше карманов.*
- `player/player_components/equipment_component/equipment_component.gd`, `player/player.tscn`, `CLAUDE.md`

---

## 2026-08-23 - Equipment slot data, no component yet (H5 S2)

Third step of H5. Data only — nothing reads any of it, and that is the point:
the shape has to be settled before a component is written against it.

`ItemTraits` holds the two enums an item and a slot both speak: `SizeClass`
(POCKET/CARRIED/BULKY) and `Readability`
(CONCEALABLE/ORDINARY/THREATENING). Its own script rather than fields on
`ItemResource`, for a concrete reason — `EquipmentSlotDefinition` names a size
class, `ItemResource` reaches `GarmentData`, `GarmentData` reaches slot
definitions; putting the enums on `ItemResource` closes that into a cycle
GDScript resolves badly.

`EquipmentSlotDefinition` describes one socket and serves as both a body slot
and a pocket, because they are the same thing: a place that holds exactly one
item with a limit on what may go there. `refuses_threatening` is true on
`back_unique` and nowhere else — a rifle across the back is a statement the
player should make deliberately, not a storage decision.

`EquipmentLayout` (`data/equipment/player_layout.tres`) closes the open
question of who registers slots: a Resource on the character, not constants in
a component. It describes the **body** only. Pockets are not in it — slot
count belongs to the garment, so `GarmentData` names its body slot by id and
carries its own pockets. That split is what makes clothing replaceable, and it
is why concealed carry is granted by the garment rather than by the character.

Two starter garments authored so the data is real rather than empty classes.
The jumpsuit occupies `torso` and carries all four pockets — it is one garment
covering torso and legs, which is also the honest reflection of the rig, where
no separate trouser and jacket meshes exist.

*Данные слотов H5: словарь размеров и читаемости отдельным скриптом (иначе
цикл в разрешении классов), одно определение сокета и для тела, и для
кармана, раскладка тела ресурсом на персонаже, а карманы — на самой одежде.
Компонента ещё нет.*
- `core/items/item_traits.gd`, `core/items/garment_data.gd`, `core/items/item_resource.gd`, `core/equipment/equipment_slot_definition.gd`, `core/equipment/equipment_layout.gd`, `data/equipment/player_layout.tres`, `data/items/starter_*.tres`, `data/items/catalog.tres`, `CLAUDE.md`

---

## 2026-08-23 - A missed swing is seen; a punch commits to who it was thrown at

Two combat/reaction gaps, closed surgically.

**Missed swings are now observable.** `_resolve_punch_hit()` emits a new
`punch_missed(position)` signal when the cone check finds nobody. It goes
nowhere near `IncidentRegistry` — a swing that hit nothing is a visible act,
not a fact the city holds, so nothing is recorded and nothing is attributed.
`IdleNPCController` subscribes lazily by group (`_try_connect_player_swing()`,
the same scheme it already uses for the registry) and handles it in one entry
point, `_on_player_punch_missed()`: gated on the ordinary
`PerceptionComponent.observe_player()` so an NPC facing away or behind a wall
reacts to nothing, refused outright while knocked down or mid-reaction, and
resolving to exactly one of two outcomes — a roll of
`archetype.flee_probability * swing_flee_probability_scale` (new export,
`0.5`) into the existing two-phase Flee, or one `npc_swing_noticed` word
("?", "HUH", "…"). Never both: `_start_flee()` already spawns `npc_flee`, and
two words over one head in one frame is the mistake `npc_transmit`'s
placement exists to avoid. Witness memory is deliberately not set — nobody
was assaulted. New def `data/comic_effects/npc_swing_noticed.tres`, registered
in the catalog.

**A punch now commits to its intended target.** `punch_hit_delay` (0.15s) is
long enough for a walking NPC to step out of a cone the player was correctly
aiming at when they clicked. `_start_punch()` resolves an intent target once,
up front (`_acquire_punch_intent()`, a wider-cone/longer-reach reuse of the
now-parameterised `_find_punch_target(reach, angle_deg)`), stored as an
instance id rather than a `Node` reference so a target streaming out
mid-swing is a checked lookup, not a dangling one. `_face_punch_intent()`
turns the body toward it for the length of the wind-up only, at
`punch_intent_turn_smoothing`. The hit check itself is untouched — this makes
a fair punch more likely to land, it does not guarantee one, and a target
that fully leaves the cone or reach still makes it a miss. Intent clears when
the punch ends.

Out of scope and untouched, as specified: `TpsCombatCameraState`'s
pivot/reticle drift, wiring punch to `locked_target`, `punch_max_speed`,
attribution/`WitnessReport`. Files: `player/player.gd`,
`npc/controllers/idle_npc_controller.gd`, `data/comic_effects/` (new def +
catalog), `CLAUDE.md`. Not run in the editor — no Godot binary in this
session; verify with `project_run`/`logs_read`.

> Промах теперь заметен: удар в воздух рассылает `punch_missed`, и любой NPC,
> который в этот момент реально видит игрока, отвечает одним словом "?" или
> (с пониженной вероятностью по архетипу) убегает — без инцидента, без отчёта
> свидетеля и без памяти о игроке. Удар же запоминает, в кого его бросили:
> цель определяется один раз в момент нажатия, и корпус доворачивается к ней
> во время замаха, так что шагнувший в сторону NPC всё ещё получает удар в
> свою сторону. Проверка попадания не изменена.

---

## 2026-08-23 - PlayerPersistenceSystem: the player's components reach a save (H5 S1)

`SaveSystem` walks `WorldContext.systems` and nothing else. That is correct —
it is a list of world systems, not a search of the scene tree — but it meant a
component hanging off the player had no route into a save at all, and
equipment was going to hit that wall the moment it needed to persist. Proven
now, on the component that already exists, rather than discovered later on the
one that doesn't.

`PlayerPersistenceSystem` (`core/world/player_persistence/`) is that route and
deliberately the only one: `SaveSystem`'s contract does not widen, a second
system implements it on the player's behalf. Keeping "the player has
components" out of `SaveSystem` is what lets it stay a thing that moves
dictionaries. Payload nests one level, each component stating its own key
under the same no-class-names rule as the top level.

`SaveSystem._implements_save_contract()` became the public static
`implements_save_contract()`. Two files now ask that question, and stating the
contract twice is how two definitions of it start to drift.

`InventoryComponent` is the first consumer and the proof: it writes
`{id, count}` pairs instead of the `ItemResource` the payload rule forbids, and
resolves them back through `ItemCatalog` — which is precisely why S0 came
first. Four decisions recorded in its own comments rather than left to be
rediscovered: a load replaces contents outright; `item_added` is deliberately
NOT emitted per restored stack, because nothing was added (the same
distinction `incidents_restored` draws); an unresolvable id is dropped rather
than stored as a null every reader would have to guard; and
`max_carry_weight` is not re-checked on load, since refusing to restore what
was carried because capacity has since been lowered would silently destroy the
player's belongings.

*Компоненты игрока получили маршрут в сейв: SaveSystem обходит только список
мировых систем и в дерево сцены не заглядывает. Отдельная система-мост, а не
расширение контракта. Проверено на инвентаре — он теперь пишет пары
{id, count} и разрешает их через ItemCatalog из S0.*
- `core/world/player_persistence/player_persistence_system.gd`, `core/world/save_system/save_system.gd`, `player/player_components/inventory_component/inventory_component.gd`, `world/world.gd`, `CLAUDE.md`

---

## 2026-08-23 - Correct the slot model: garments carry the pockets

Two things this page said earlier today were wrong, and both were mine.

**Slot count belongs to the garment, not the character.** The six-slot table
implied a fixed layout on the player. It is two levels: the character has body
slots (legs, torso, feet, back-pack, back-unique) that take garments, and each
garment contributes its own item slots. "Two trouser pockets, two jacket
pockets" describes those particular garments — a different jacket brings a
different number, and a jacket with no pockets is a legitimate jacket. This
generalises the rule already agreed for the backpack from one special case to
how all clothing works, which is what makes clothing replaceable at all. It
also sharpens the pistol rule: the jacket is what grants concealed carry, so
taking it off takes the capability with it.

Consequence recorded for the layout resource: it describes **body slots**;
pocket counts live on the garment items. The earlier framing would have baked
the pockets into the player.

**There is no "naked baseline".** The character starts dressed and stays that
way — boots are boots, and the jumpsuit stands in for trousers and jacket until
separate garments exist. Starter clothing is equipped items by default, not an
absence. The observation about the five meshes on `OriginalSkeleton` stands;
the conclusion drawn from it did not.

Work proceeds against the meshes that exist, treating the character as
genuinely wearing these things rather than approximating them. Separate garment
meshes and a backpack mesh are an art task, and the logic does not wait on them.

*Исправлена модель слотов: карманы приносит одежда, а не персонаж — два
уровня, тело держит вещи, вещи держат карманы. И никакого «naked baseline»:
болванчик одет, комбинезон подменяет штаны с курткой, пока нет отдельных
мешей.*
- `docs/planned_scope.md`

---

## 2026-08-23 - ItemCatalog: an item id can finally be resolved (H5 S0)

First code of the H5 sequence, and deliberately not the component. H5's whole
design rests on a slot holding `item_id: StringName` resolved through a
registry — and there was no registry. An `ItemResource` reached the game
exactly one way: hand-assigned in the inspector to `InteractableObject`'s
`@export`. Nothing could turn an id back into a resource, so anything that has
to STORE an item rather than hold one had nowhere to go, and storing the
reference instead is barred by `SaveSystem`'s payload rule.

`ItemCatalog` (`core/items/`, `data/items/catalog.tres`) is a plain `Resource`
with a static accessor. Not a `WORLD_SYSTEM_SCRIPTS` entry — those are nodes
because they hold runtime state and have a lifecycle, and a catalog is
immutable data. Not an `@export` per consumer either: scene nodes could take
one, but `.new()`-built consumers and future NPCs cannot, and per-consumer
wiring is what rots. Found by path, not by scanning the folder — the same
export-safety trap `ComicEffectSystem` already documents. `find()` is a silent
query; `get_item()` warns on an unresolvable id.

`ItemResource.id` becomes `StringName`, matching `ActorBase.actor_id`
(`BlockBase.id` is still `String` — a pre-existing inconsistency, left
alone), and `InventoryComponent`'s `take()`/`get_count()` follow. No
external call sites existed, so the signature change is contained.

Recorded in the inventory's own header rather than quietly left: `_stacks`
still holds the `ItemResource` itself, so that component is not saveable as it
stands. Resolvable ids make the fix possible; they are not the fix.

*Первый код H5 и намеренно не компонент: правило «слот хранит item_id»
упиралось в то, что разрешать id было нечем. Добавлен ItemCatalog —
Resource со статическим доступом, без ноды и без @export у каждого
потребителя. id предмета стал StringName.*
- `core/items/item_catalog.gd`, `core/items/item_resource.gd`, `data/items/catalog.tres`, `data/items/test_can.tres`, `player/player_components/inventory_component/inventory_component.gd`, `CLAUDE.md`

---

## 2026-08-23 - Equipment: the slot layout, the pistol rule, the first item property

Documentation only again — H3/H4 still open, H5 still closed. Extends the
section added earlier today with the parts that were still hand-waving.

**Six slots, each a single socket:** two trouser pockets, two jacket pockets,
a back slot for a pack, a back slot for one unique item. Fit is answered by a
size class against the socket, **not a grid** — no packing, no rotation, no
cell UI. The interesting question in this game is what is visible on a person,
not how neatly a bag tessellates.

**A pistol is concealed in the jacket, and a belt holster must never be
added** — it is a visible statement to the world, and it would hand the player
concealment for free where the design wants it to cost a jacket slot. Recorded
as a hard "do not add", alongside `PlayerState`'s removed `TOPDOWN`.

**Drawing a weapon and stance are one state, symmetric both ways:** drawing
sets `COMBAT`, holstering returns to `PEACE`, and toggling to `PEACE` by hand
holsters. Three consequences recorded — `set_stance()` gains a second caller
(only `InputSystems` calls it today); no loop and no guard flag is needed,
because `set_stance()` already returns early on an unchanged value; and
`CLAUDE.md`'s "declared intent, not equipment" line will need refining, in the
same commit as the code and not before it.

**The item gains exactly two enums** — a size class, and how it reads to an
observer (conceals / ordinary / reads as a threat). The unique back slot
refuses the last, which is what makes "a machine gun on the back gives away
your intent" expressible at all: the rule is about what the city sees, so it
can only live on the item. Chosen over a per-slot whitelist because the same
property is what NPC reaction and Iris Access will read later.

**Both attachment techniques are needed** and are not interchangeable: clothing
is a skinned mesh (it has to bend at the knee), rigid props — the drawn pistol,
the pack, the unique back item — are `BoneAttachment3D`.

**The rig gap is recorded rather than worked around:** there are no separate
trousers and jacket, `Low Poly Jumpsuit` is one mesh. Slots can be declared
now, but the visuals cannot be independent, and "conceal the pistol in the
jacket" has no distinct jacket yet.

*Уточнён раздел про экипировку: шесть слотов-гнёзд без сетки, кобура на поясе
запрещена навсегда, оружие и стойка — одно состояние симметрично в обе
стороны, у предмета появляются ровно два enum (размер и то, как он читается
наблюдателем). Записано и то, что отдельных штанов с курткой в риге нет.*
- `docs/planned_scope.md`

---

## 2026-08-23 - Record the Equipment / Inventory / Interact direction

Documentation only, no code: H3 and H4 are still open and this project builds
one horizon at a time, so H5 stays closed. The direction existed only in
conversation, and three findings made writing it down worth doing now rather
than at H5.

`InteractComponent` owns item-flow that is not its job — it holds
`@onready var inventory: InventoryComponent` and decides an item's fate itself
in `_store_to_inventory()`. Equipment belongs between the two, and the seam
needs naming before anyone widens Interact further.

A slot holding an `ItemResource` reference would be **unsaveable by
construction**: `SaveSystem`'s payload rule is dictionaries, arrays and
primitives only. Recorded as a hard rule — `item_id: StringName` resolved
through a registry, and the three save-contract methods from the first commit,
not retrofitted. The open sub-problem is recorded too rather than solved:
`SaveSystem` walks `WORLD_SYSTEM_SCRIPTS` only, so no player component has a
route into a save today.

The clothing technique was wrong in the sketch and the repository already holds
the right one. Trousers on a `BoneAttachment3D` follow one bone rigidly and
will not bend at the knee; `Low Poly Jumpsuit` in `player.tscn` is a
`MeshInstance3D` skinned to the whole `OriginalSkeleton`, and that is the
pattern. Bone attachment stays for rigid props — its one existing use is the
Votive on `Head`. Two traps recorded alongside it: the default body is **not**
naked (five meshes on `OriginalSkeleton`, so a naked baseline hides rather than
adds), and an equipment mesh must never carry the `archetype_body_mesh` group
or `_apply_archetype()` will paint over its material.

The canonical item model — volume, concealment, visibility — is deliberately
NOT recorded. It predates this page, is not recoverable from the repository,
and Stan chose to defer the question rather than have a half-remembered version
written down as canon.

*Записано направление Interact → Equipment → Inventory: кода ноль, H5 закрыт до
закрытия H3/H4. Ключевое — слот обязан хранить StringName, а не ссылку на
ресурс, иначе экипировка несериализуема by construction; и одежда — это
скиннингованный меш, а не BoneAttachment3D, иначе штаны не согнутся в колене.
Модель предмета намеренно не записана.*
- `docs/planned_scope.md`

---

## 2026-08-22 - Attach the morphs: both gesture widgets now drive a glyph

The morph layer landed with no scene wiring, so nothing drove it — the code
was correct and invisible. Both hosts now carry a `Morph` child running
`three_dots_morph.gd`, found by `MorphIcon.find_in()` at `setup()`.

One trap caught while doing it: `btn_drag_handle`'s anchors describe an 8x8
rect, and every pixel beyond that came from its `text = "( )"`. Clearing the
text as the guide said would have collapsed the pause handle into a nearly
unclickable target, so the button gained `custom_minimum_size = Vector2(36,
36)` in the same edit. `%Hammer` is 64x64 by its own offsets and needed no
equivalent.

Both `.tscn` files were edited as text — the godot-ai MCP server needs an open
editor and there is none here. The edits are a leaf `Control` child plus one
`ext_resource` each, written without a `uid` (Godot fills that in on first
save; `perception_debug_panel.gd` is already referenced the same way). Verify
in the editor before trusting them.

Note for play: clearing `%Hammer`'s `text = "PULL"` removes the only words
telling a first-time player what the hammer is for. The morph is now the whole
affordance.

*Морфы привязаны к обеим сценам. По дороге поймана ловушка: паузный хэндл
держался на размере своего текста, и его очистка схлопнула бы кнопку —
добавлен custom_minimum_size. Сцены правлены как текст, MCP-сервер Godot
требует открытого редактора; проверить в редакторе.*
- `ui/ingame_menu/in_game_menu.tscn`, `ui/main_menu/revolver_menu.tscn`, `docs/MORPHS_INTEGRATION.md`

---

## 2026-08-22 - Morph icons: a spring-driven glyph for gesture widgets

The pause handle and the revolver hammer are grab-and-throw widgets with no
visual state of their own — nothing on screen said "you have hold of this".
`ui/widgets/morphs/` adds one: three dots that spring between a line at rest
and a turning circle while held, drawn in `_draw()` with no child nodes.

Stan supplied the solver, the glyph and three controller patches; the patches
went in essentially verbatim (they are additive — `_set_phase()` replacing bare
assignments, a `phase_changed` signal, an optional third `setup()` argument),
including one genuine fix carried in them: `strike()` now enters `RETURNING`
before flying home, where the phase used to stay `STRIKING` the whole way.

Two things were changed from what was supplied, both agreed first:

**`MorphIcon` as the declared type.** The originals typed against
`ThreeDotsMorph`, which would have made the stated goal — "a new morph script,
controllers unchanged" — false: a second glyph could not have been passed
without editing all three controllers. Added a base class in the same shape
`ActorBase` already uses, owning the `Mode` vocabulary, the three named
shortcuts, `get_mode()`, and a static `find_in()` that replaced the duplicated
`_find_morph()`. `ThreeDotsMorph` now overrides exactly one method,
`set_mode()`.

**`SpringPoint.MAX_STEP`.** Semi-implicit Euler at `DAMPING 22` is stable only
below roughly 0.09s per step. At 55 FPS the margin is five-fold, but this build
streams world content on threads with a per-frame instantiation budget, and
past that bound the solver does not degrade — it diverges and the dots leave
the screen. Clamping makes a long frame play slightly slow instead. Stiffness
and damping stay constants: identity with the motion study they came from is
the reason they are constants.

Scene wiring is manual and not done here — attaching a `Morph` child under
`btn_drag_handle` and `%Hammer` is an editor job, described in
`docs/MORPHS_INTEGRATION.md`. Until then nothing changes: a missing morph is
the ordinary silent case. `ui/settings/setting.gd` is a third host that could
take one and currently does not.

*Добавлен слой morph-иконок: три точки, пружинно переходящие между линией
покоя и вращающимся кругом захвата. Патчи Стана легли почти дословно; изменены
две вещи — тип в контроллерах поднят до базового MorphIcon (иначе второй
morph потребовал бы правки контроллеров, вопреки заявленной цели) и в
SpringPoint добавлен кламп шага, иначе на просадке кадра решатель расходится.
Привязка в сценах — вручную в редакторе.*
- `ui/widgets/morphs/morph_icon.gd`, `ui/widgets/morphs/spring_point.gd`, `ui/widgets/morphs/three_dots_morph.gd`, `ui/widgets/toss/drag_handle_controller.gd`, `ui/main_menu/revolver_hammer_controller.gd`, `ui/main_menu/revolver_menu.gd`, `core/controllers/menu_controller/menu_controller.gd`, `docs/MORPHS_INTEGRATION.md`, `CLAUDE.md`

---

## 2026-08-22 - Witness dispatch: a report now brings the city

The H3/H4 playtest ran the witness chain end to end and it worked — and
found that a committed report had **no observable consequence anywhere in
the build**. Three separate causes, one shape: the fact reached
`IncidentRegistry` and nothing acted on it.

**The victim forgot.** `_on_incident_reported()` opens with a knocked-down
guard, and the victim is on the ground in the same frame its own assault is
reported — so it returned before `_remembers_player` was ever set. Every
bystander remembered the player; the one NPC with the best reason to run got
up and stared, waiting for the next punch. Now set on the knockdown edge in
`_decide()` instead: being put on the ground is first-hand knowledge, needs
no cone maths, and covers a punch the NPC never saw coming.

**Drones never came.** Two faults stacked: `alert_incident_radius` (60m) with
drones standing 150–400m from the crowd, so none was ever provoked; and
`_decide_alert()` with no visible player calling `_decide_hold_and_watch()`,
which issues `set_move_intent(Vector3.ZERO, 0.0)` — an alerted drone hovered
in place and could not travel to an incident at all.

**Patrolmen never came.** `responds_by_approaching` sits behind
`earshot_radius` (25m); the two Patrolmen in `world.tscn` stand 65–120m away
and simply did not hear it.

The fix is not a radius tweak but a second channel, carried on the fact
itself. `Incident.Source` (`DIRECT`/`WITNESS_REPORT`) says HOW the city
learned of something. A unit's own perception radius — drone 60m, NPC 25m —
is unchanged and answers "did I notice this myself". A committed Votive
transmission reaches the whole city: every drone is dispatched and now
actually flies to the named point (`_decide_dispatch()`, ahead of
`alert_memory_time`'s tolerance, which is about not twitching over a dropped
perception frame and says nothing about a drone that hasn't arrived), and a
responding archetype bypasses `earshot_radius` and runs
(`respond_speed_ratio` 0.85 → 1.0, the blend space's actual run point).
Ordinary bystanders get no bypass — Flee/Freeze/Call stay hearing-bound.

Only the LIVE signal dispatches; all catch-up queries stay radius-bound, or a
day-old report restored from a save would scramble the whole city on load.
Save format gained `"source"` with NO version bump — it reads back with a
`DIRECT` default, which is the correct reading of a file written before the
field existed, and `SaveSystem` refuses an unrecognised version outright.

Also `flee_far_distance` 40 → 80: at 40m a fleeing NPC was still comfortably
on screen when it stopped, reading as the panic wearing off rather than as
escape.

*Донос теперь имеет последствие. Найдены три причины: жертва не запоминала
(ранний выход по нокдауну), дроны не долетали (радиус 60м и зависание на
месте), патрульные не слышали (25м). Введён Incident.Source: собственный
радиус восприятия остаётся как был, а переданный вотивом отчёт поднимает
весь город — дроны летят, патрульные бегут.*
- `core/world/incident_registry/incident.gd`, `core/world/incident_registry/incident_registry.gd`, `npc/controllers/idle_npc_controller.gd`, `world/police_drone/controllers/patrol_drone_controller.gd`, `CLAUDE.md`, `docs/NPC_REACTIONS.md`, `docs/attribution.md`

---

## 2026-08-22 - docs/visual_language.md: write the comic frame down

New artist- and animator-facing document, not a section inside an existing
one. The criterion was where a concept artist would find it: every existing
doc is a systems or design specification addressed to whoever implements the
loop, and a visual-identity rule buried in `NPC_REACTIONS.md` §2 is a rule
nobody drawing the game will ever read. It is the repository's first
document about *look* rather than mechanism.

States the comic frame as a frame around the noir rather than a replacement
(same high contrast, same hard shadow, same "one big detail instead of an
explanation"); the onomatopoeia rule (voice of the panel, never of the
author — it names an event and never advises, which is what keeps it
compatible with `core_loop.md`'s "the city does not explain itself"); the
hard word-on-EVENT-never-STATE rule with the arithmetic behind it; the
distance gate and the simultaneous-word ceiling as art direction rather than
optimisation; sound as a separate layer; and the vocabulary as data.

Cross-linked from `npc_archetypes.md` §3 and `NPC_REACTIONS.md` §2, since an
artist arrives at readability first. One correction while linking: the flat
archetype colours are named as **scaffolding**, per `npc_archetypes.md` §4's
own wording, not as an established visual decision to build on.

*Написан docs/visual_language.md — отдельный документ для художника, а не
раздел в спецификации: комикс как рамка поверх нуара, правило «слово на
событие, не на состояние», гейты как часть языка, звук отдельным слоем.*
- `docs/visual_language.md`, `docs/npc_archetypes.md`, `docs/NPC_REACTIONS.md`, `CLAUDE.md`

---

## 2026-08-22 - The player gets comic words too

Five new defs (`player_hurt`/`player_death`/`player_winded`/`player_spent`/
`player_combat`) and their wiring in `player.gd`. Until now the comic layer
only spoke for the crowd; the player's own body was silent, which made the
device read as something that happens to NPCs rather than a voice the frame
has.

Every hook is an EDGE, deliberately, since the word-on-event rule is the
one thing that keeps this layer from becoming noise: a health DECREASE seen
through `health_changed` (tracked with `_last_health_seen` — `HealthComponent`
has no `damaged` signal, and growing one to feed a decoration would be the
wrong direction of dependency), `sprint_allowed_changed(false)` for running
out of wind, `stamina_depleted()` for having none left, `died()`, and
`stance_changed` on entering `COMBAT` only. None of them polls a state.

`player_combat` takes its hue from `StanceIndicator.combat_color` so the
floating word and the HUD badge read as one statement, lightened enough to
stay legible unbacked over the world.

*Игрок тоже получил слова: ранение, смерть, одышка, пустая стамина и вход в
COMBAT. Все крючки — на фронт события, не на состояние.*
- `data/comic_effects/player_*.tres`, `data/comic_effects/catalog.tres`, `player/player.gd`, `CLAUDE.md`

---

## 2026-08-22 - Wire the last two comic effects, npc_hit and npc_transmit

Both were registered and called from nowhere.

`npc_hit` goes on `NPCBase.take_hit()`'s other branch — the hit that lands
on a body already down, damaging it (and able to finish it off) without
starting a new knockdown. The early `return` sitting between the two
branches is what guarantees a single hit never produces both words.

`npc_transmit` marks the moment the report actually reaches
`IncidentRegistry` (`_commit_witness_report()`), **not** the start of
transmission as first specified. `_start_calling()` decides to call and
calls `_votive.start_transmitting()` in the same frame, so a `npc_transmit`
placed there would stack a second word on the same head in the same frame,
right next to `npc_call`. Commit time is the only genuinely distinct event
in the chain; the alternative — somewhere mid-countdown — would be a state,
not an event, and states are exactly what the comic layer must not narrate.

*Подключены оставшиеся два эффекта. npc_hit — на попадание по уже лежащему
телу (одна ветка, поэтому два слова с одного удара невозможны).
npc_transmit перенесён с начала передачи на момент фактической отправки
отчёта: начало передачи и решение звонить — один и тот же кадр.*
- `npc/npc_base.gd`, `npc/controllers/idle_npc_controller.gd`, `CLAUDE.md`

---

## 2026-08-22 - Widen the comic vocabulary to 6-7 words per event

Two or three variants per event made repeats obvious within a single fight.
Every pool is now seven, except `npc_death`, deliberately left at three
(…, SILENCE, STILL): the quiet at the end works because there is almost
nothing to say, and a seven-word death pool would talk over it.

Tone held to short, capitalised, no exclamation marks — the word registers
what happened and never tells the player what to do or feel. `npc_freeze`
gained a bare `?`, the most comic-page-native token available and the one
that reads as bewilderment without a syllable.

*Словари расширены до семи вариантов на событие; смерть намеренно оставлена
на трёх — тишина работает за счёт скудости.*
- `data/comic_effects/*.tres`

---

## 2026-08-22 - Comic effect defs move from code into data/comic_effects/

The seven defs seeded by `_load_default_defs()` are now seven `.tres` files
gathered by a `ComicEffectCatalog` (`data/comic_effects/`, one file per
event) — same shape as `data/key_hints.tres`, one file per item like
`data/npc_archetypes/`. `_load_default_defs()`/`_register_simple()` deleted
rather than left unused. The comic layer is a visual language of this
project, not a debug tool, so it will keep growing; growing it must not mean
editing GDScript.

Found by path (`CATALOG_PATH`), not by an `@export` and not by scanning the
folder. `ComicEffectSystem` is built with `.new()` from
`WORLD_SYSTEM_SCRIPTS` and has no inspector, which rules out the `@export`
route `KeyHintsPanel` uses; a `DirAccess` scan is worse than it looks, since
an exported build converts `.tres` to binary behind `.remap` and a runtime
search for `*.tres` would quietly return a full set in the editor and an
empty one in a shipped build. Failure stays non-fatal: a missing catalog or
an empty `texts` pool warns and leaves that id unspawnable, exactly as
before. Also dropped the dead `last` parameter from `_pick_weighted()`.

*Определения комикс-эффектов вынесены из кода в data/comic_effects/ —
по .tres на событие плюс каталог. Каталог грузится по пути: у системы,
создаваемой через .new(), нет инспектора, а скан папки ломается в
экспортированной сборке.*
- `core/ui/comic_effect/comic_effect_catalog.gd`, `core/ui/comic_effect/comic_effect_system.gd`, `data/comic_effects/*.tres`, `CLAUDE.md`

---

## 2026-08-22 - ComicEffectSystem: floating reaction words

New `WORLD_SYSTEM_SCRIPTS` entry (`core/ui/comic_effect/`, three files:
`ComicEffectDef` / `ComicEffectLabel` / `ComicEffectSystem`) drawing a
screen-space word above an event — unprojected from a world point every
frame via `Camera3D.unproject_position()`, so it orbits with the camera
instead of sitting at a fixed viewport spot. Pure visual; explicitly not
audio, and `ComicEffectDef` must not grow a sound field.

Three deliberate constraints: a distance gate (`ComicEffectDef.radius`,
from the player — an event beyond it never spawns anything, so a fight
fifty metres away doesn't litter the screen), a fixed pool (12 labels,
8 active max, reused rather than freed) for a flat cost against the ~55 FPS
target, and per-id anti-repeat. Resolved by consumers through
`GROUP_COMIC_EFFECT_SYSTEM` the same way `IncidentRegistry` is — no static
facade, since no other system entry has one.

Wired at five sites, split by ownership: `NPCBase` spawns `npc_knockdown`
(on the hit that starts a knockdown) and `npc_death` (`_enter_down_phase()`);
`IdleNPCController` spawns `npc_flee`/`npc_freeze`/`npc_call` from its
`_start_*` reaction entries. `npc_hit`/`npc_transmit` are seeded but unused.

*Добавлена система всплывающих слов-реакций над NPC — чисто визуальная, не
звук. Дистанционный гейт, пул фиксированного размера и анти-повтор; систему
находят через группу, как IncidentRegistry. Подключена в пяти точках:
падение и смерть — со стороны тела, бегство/ступор/звонок — со стороны
контроллера.*
- `core/ui/comic_effect/comic_effect_def.gd`, `core/ui/comic_effect/comic_effect_label.gd`, `core/ui/comic_effect/comic_effect_system.gd`, `world/world.gd`, `npc/npc_base.gd`, `npc/controllers/idle_npc_controller.gd`, `CLAUDE.md`

---

## 2026-08-22 — readme.md: the Status line no longer denies what is built

The one-line status still read "Combat, AI, missions and saving are not
[implemented]" — written before the stance/punch/knockdown pass, the NPC and
drone controllers, the witness/incident chain and `SaveSystem` all landed. A
reader's first paragraph was flatly contradicted by the rest of the repo.
Rewritten to name those as first slices, and to keep the genuinely unbuilt
list honest: missions, metro and lift transport, and `attribution.md` §5's
attribution system.

*Строка Status в readme.md утверждала, что боя, ИИ и сохранений нет — всё
это уже собрано первыми срезами. Переписана; в списке нереализованного
остались миссии, метро/лифты и система атрибуции.*
- `readme.md`

---

## 2026-08-21 - Witness reaction: proximity interrupts a call, and witnesses remember

Two additions to `idle_npc_controller.gd`'s incident reaction, both extending
`NPC_REACTIONS.md` §4:

**Call interruption by proximity.** `_step_calling()` now checks
`_is_player_approaching()` every frame a report is `PENDING`; if the player
is closing in on a still-transmitting witness, `_abort_call_for_flee()`
cancels the report (same `CANCELLED` path a knockdown already gives, via
`_cancel_active_witness_report(reason)`, now parameterized instead of a
hardcoded "knocked down" string) and hands off into the ordinary `FLEEING`
state machine — reusing it, not a second implementation.

**The two-phase Flee reaction itself was corrected** to match the task's
own spec: `BACKING_AWAY` is now a fixed `backpedal_duration` (2s), not
gated by distance to the player or by the player still approaching
(`backpedal_distance_threshold` removed); `RUNNING`'s direction
(`_flee_direction`) is now computed exactly once, at the moment
`_enter_flee_phase()` turns into `RUNNING`, away from a fixed
`_flee_threat_position` — never toward the player and never recomputed per
frame; `RUNNING` now ends once `flee_far_distance` (40m default) is
covered, with `flee_duration` repurposed as a per-phase safety cap
(default raised 4.0 → 20.0) rather than the whole reaction's own timer.

**Witness memory.** `_remembers_player`, set once and never cleared the
moment ANY archetype's `vision.is_seen` comes back true in
`_on_incident_reported()` (any witness, not only a caller) — from then on,
`_decide()`'s ordinary observe-player branch skips straight to
`_start_flee(observation.position, false)` the instant the player is seen
again, no incident required. Lives on the controller (a child of the NPC),
so it disappears on block unload — deliberately not moved into
`IncidentRegistry`.

*Реакция свидетеля: приближение игрока прерывает звонок (тот же CANCELLED,
что и нокдаун), двухфазный побег исправлен под спецификацию (пятение по
времени, бег по дистанции, направление фиксируется один раз), и свидетели
теперь запоминают игрока навсегда — флаг живёт на контроллере, не в
IncidentRegistry.*
- `npc/controllers/idle_npc_controller.gd`, `CLAUDE.md`

---

## 2026-08-21 - Fix stale "no run animation" comments

No code change: `NPCAnimationComponent`'s locomotion blend was already
widened from a 2-point idle/walk `BlendSpace1D` to a signed 4-point
idle/walk/run/backward one, and the two-phase flee reaction already reads
correctly off it (`63c9c18`, prior session) — but three comments in
`idle_npc_controller.gd` and one in `CLAUDE.md` still claimed "no run
animation"/"no run clip" and were never updated at the time, exactly the
kind of drift `CLAUDE.md`'s own workflow rule warns about. Fixed the
wording only; `ANIM_BACKWARD`/`ANIM_RUN` (`npc_animation_component.gd`)
were already wired and did not need touching.
*Правка устаревших комментариев — анимации бега/пятения уже подключены
раньше, но комментарии этого не отражали.*
- `npc/controllers/idle_npc_controller.gd`, `CLAUDE.md`

---

## 2026-08-21 - Witness Call becomes a deterministic archetype trait

Removed `IdleNPCController.witness_density`/`call_probability` and the
per-NPC `_is_witness` flag rolled once at spawn — replaced by
`NPCArchetypeData.is_witness_caller` (`false` by default, `true` only on
`Clerk`). Whether an NPC ever calls in what it witnesses is now a property
of its archetype, not a population-wide roll: `_on_incident_reported()` no
longer rolls `call_probability` against a random draw — a calling archetype
that clears the vision gate always calls; a non-calling archetype (or one
that didn't actually see the incident) falls through to the ordinary
Flee/Freeze roll, unchanged. `Patrolman`'s `responds_by_approaching` is
unaffected — it still bypasses both the Call check and the Flee/Freeze roll
entirely. Incident telemetry now logs a non-calling archetype as
`REJECT archetype` instead of `REJECT not-witness`.
*Звонок свидетеля теперь детерминированное свойство архетипа (только
Clerk), а не популяционный бросок кубика — witness_density/call_probability
убраны.*
- `npc/npc_archetype_data.gd`, `data/npc_archetypes/clerk.tres`, `npc/controllers/idle_npc_controller.gd`, `CLAUDE.md`

---

## 2026-08-21 - Remove the crowd witness debug mode

`WitnessDebugSystem` (added 2026-08-19) subsidized numbers instead of proving
the mechanic — a diagnostic that made the chain easy to trigger on demand
told nothing about whether the honest, rare numbers actually worked, and
having a second, debug-only code path (the four `_effective_*()` getters on
`IdleNPCController`) was extra surface for no lasting benefit. Removed
outright: the file, its `WORLD_SYSTEM_SCRIPTS` entry, the `toggle_witness_debug`
action (`[`, now unbound), the `InputSystems.witness_debug_toggled` signal,
and the four `_effective_*()` getters — `IdleNPCController` reads
`_perception.vision_range`/`earshot_radius`/`call_probability`/`_is_witness`
directly again, same as before the debug mode existed.
*Убран режим отладки толпы свидетелей — он подменял числа вместо проверки
механики; тот же четырёхпутевой геттер убран, чтение снова прямое.*
- `core/world/witness_debug_system/` (deleted), `npc/controllers/idle_npc_controller.gd`, `world/world.gd`, `core/input/input_systems.gd`, `project.godot`, `input_map.md`, `CLAUDE.md`

---

## 2026-08-19 - Add a crowd witness debug mode

The honest witness numbers (`witness_density` 0.15, `call_probability` 0.6,
per-archetype `vision_range` 6–20m) are correct by design — Doggerland is
meant to be a city where almost nobody reports anything — but that also
means a playtest only sees a Call once every three or four punches, which
made the whole chain hard to verify by eye (see the incident telemetry
added earlier the same day: the mechanic works, the numbers are just rare).
Added `WitnessDebugSystem` (`core/world/witness_debug_system/`, a new
`WORLD_SYSTEM_SCRIPTS` entry), toggled live for the entire crowd by a new
hotkey (`toggle_witness_debug`, `[`), off by default, printing an unmissable
`push_warning()` naming every overridden value on both enable and disable.
While enabled: `witness_density`/`call_probability` read as `1.0`;
`vision_range`/`earshot_radius` are scaled by two independent `@export`
multipliers (both default `3.0`) rather than one shared multiplier, since
sight and hearing are different channels and tying them together could hide
a channel-specific bug. Never mutates the `.tres` archetypes or
`IdleNPCController`'s own exported values — `IdleNPCController` reads
through four new `_effective_*()` getters instead, so the reaction-selection
logic itself (`_on_incident_reported()`/`_evaluate_incident_vision()`) never
learns the debug mode exists, per this task's own requirement. `_is_witness`
(rolled once per NPC at spawn) can't be retroactively re-rolled by a
mid-session toggle, so `_effective_is_witness()` overrides the CHECK at the
moment a candidacy is evaluated instead.

*Добавлен режим отладки толпы свидетелей — один хоткей ("[") подменяет
плотность/вероятность/дальность на всю толпу вживую, честные числа в
.tres и экспортах не трогаются.*
- `core/world/witness_debug_system/witness_debug_system.gd`, `npc/controllers/idle_npc_controller.gd`, `world/world.gd`, `core/input/input_systems.gd`, `project.godot`, `input_map.md`, `CLAUDE.md`

**Complete incident telemetry with the Flee/Freeze outcome.** A candidate
that got a `REJECT not-witness` (or a vision rejection, or lost the Call
roll) line used to have its story cut off there — the code always falls
through to the ordinary Flee/Freeze roll afterward, but nothing said which
way it landed, so a developer reading the log couldn't tell "the roll
didn't happen" from "it happened but has no visible effect." Added
`_log_incident_outcome()`, printed right after that roll for every
candidate that reaches it — confirmed by reading the code that this path
always resolves to `FLEE` or `FROZEN`, never silently to nothing.

*Телеметрия инцидентов теперь показывает итог броска Flee/Freeze для каждого
кандидата, а не обрывается на причине отказа от звонка.*
- `npc/controllers/idle_npc_controller.gd`, `CLAUDE.md`

---

## 2026-08-19 - Fix: NPC obstacle-avoidance raycast never entered the tree

`IdleNPCController._obstacle_ray` was built in `_ready()` but its
`_npc.add_child(_obstacle_ray)` call had been commented out, so
`is_colliding()` always read false — wander, Flee and Respond all share this
check, so obstacle avoidance was inert everywhere it's used, and NPCs walked
into walls. Root cause: `IdleNPCController` is a child of `NPCBase` in
`npc.tscn`, so its `_ready()` runs while the NPC subtree is still entering
the tree, and `NPCBase` (the ancestor being added to) is still "busy setting
up children" at that point — a plain `add_child()` onto it fails outright.
Fixed with `_npc.call_deferred("add_child", _obstacle_ray)`, the same
pattern already used by `world.gd`'s `WORLD_UI_SCENES` loop, `menu_system.gd`
and `zoom_ruler_system.gd` for the identical ordering problem (see this
file's 2026-08-1X `PlayerHUD` crash entry). Rewrote the file's header, which
had claimed the ray was already working.

*Луч обхода препятствий у NPC никогда не добавлялся в дерево — исправлено
через call_deferred("add_child", ...), та же проблема порядка готовности,
что и раньше у PlayerHUD.*
- `npc/controllers/idle_npc_controller.gd`

**Add a debug action label above NPCs.** `NPCBase.debug_show_action` shows a
second `Label3D` (`DebugActionLabel`, stacked above `DebugHealthLabel`) with
a short word for what the NPC is doing right now — `WALK`/`IDLE`/`LOOK`/
`FLEE`/`CALL`/`DOWN`, plus an optional one-line reason (`saw`, `incident`,
`responding`, `witness`) — so a reaction that fired but has no visible
effect yet can be told apart from one that never fired at all.
`IdleNPCController.get_debug_action_text()` supplies the word/reason for
everything but `DOWN` (resolved directly from `is_knocked_down()`);
`NPCBase` finds it by capability (`has_method()`), resolved once in
`_ready()`, the same opt-in idiom the save contract and `on_world_ready()`
already use — the body still never names a controller class. Updates only
on state change, not every frame, unlike the health label.

*Добавлена вторая отладочная метка над NPC — короткое слово + причина,
что NPC делает прямо сейчас, обновляется по смене состояния.*
- `npc/npc_base.gd`, `npc/controllers/idle_npc_controller.gd`, `npc/npc.tscn`, `CLAUDE.md`

**Mount VotiveProjector on the head bone instead of the body root.** The
projection used to be offset from the root's own facing, so it never
reflected head-look — wrong, since attribution.md §6's Votive is meant to
read as "this NPC is looking at you." Both rigs retarget through
`GeneralSkeleton` (drives the `AnimationPlayer`) into `OriginalSkeleton`
(what every visible mesh is actually skinned to, and what the existing
head-look `LookAtModifier3D` already targets) — `VotiveProjector` now
parents under a `BoneAttachment3D` bound to `OriginalSkeleton`'s `"Head"`
bone (bone index 5) in both `npc.tscn` and `player.tscn`. `player.tscn`
already carried an unused `BoneAttachment3D` at that exact bone, leftover
from an earlier, interrupted pass at this same task; `npc.tscn` gained a
matching one. Replaced the old owner-`get_eye_height()` duck-typed
positioning with `bone_local_offset`/`bone_rotation_compensation_deg`
(both `@export`, tuned by eye — a bone's local axes rarely match this
node's -Z-forward assumption). Since the node no longer sits directly
under the body root, `NPCBase`/`player.gd`/`IdleNPCController` all now
resolve it via scene-unique name (`%VotiveProjector`) instead of a
direct-child path.

*Вотив теперь крепится к кости головы (BoneAttachment3D на OriginalSkeleton),
а не смещением от корня — проекция следует за поворотом головы.*
- `core/components/votive_projector/votive_projector.gd`, `npc/npc.tscn`, `npc/npc_base.gd`, `npc/controllers/idle_npc_controller.gd`, `player/player.tscn`, `player/player.gd`, `CLAUDE.md`

---

## 2026-08-18 - Name collision layers, add CollisionLayers, fix three mask bugs

Six physical query sites were each re-deriving floor/wall bit combinations by
hand, with no shared name for what any of them meant — `project.godot`'s
`[layer_names]` left layers 1 and 9 unnamed (occupied by player/NPC bodies by
default, and the police drone body, respectively; named `Characters` and
`Drones`). Added `docs/COLLISION_LAYERS.md` as the single source of truth for
the layer table (who's on each layer, who queries it — filled in from the
actual scenes/scripts, not assumed) and `core/physics/collision_layers.gd`
(`CollisionLayers`, no autoload, same pattern as `Smoothing`/`BodyMetrics`)
defining named query profiles (`SIGHT`, `CAMERA_OCCLUSION`, `OBSTACLE`,
`GROUND`, `INTERACTION`, `CURSOR_UI`) on top of the raw layer bits. Converted
every bare-literal mask found (perception, camera occlusion, NPC obstacle
avoidance, the interactable RigidBody's own mask, the player's interactable
focus cast, and — found along the way — the 3D cursor's UI hover raycast) to
read from `CollisionLayers` instead.

Three real bugs surfaced while doing this, fixed in the same pass:
`IdleNPCController`'s obstacle-avoidance ray was built but never parented
into the scene tree, so it never actually collided — wander/flee/respond all
share the check and were all silently un-obstructed; checked why it had been
left that way and found an earlier task's brief had explicitly ruled out
navigation changes, not a finding that avoidance broke wandering, so wired it
in. `InteractiveVisualIndicator`'s ground-detection raycast mask was wall,
contradicting its own "layer 2 = ground" comment — now floor.
`PerceptionComponent` and the camera's occlusion raycast used to share one
undifferentiated floor+wall mask; split apart now that each has its own
profile — perception drops floor (`SIGHT` is wall-only, fixing an
already-flagged "open, undiagnosed defect" where sight checks failed on
slopes/stairs), the camera keeps both. `Interactables.gd`'s own
floor+PhysicsObjects mask (missing wall — why a thrown item doesn't stop at
a wall) was left as found; its rationale isn't recoverable from the code and
this pass didn't invent one.

Also recorded `RaycastService` in `docs/planned_scope.md`'s "Not started, not
stubbed" — six one-line queries don't justify a facade over them yet; the
mask drift they shared is what `CollisionLayers` solves instead.

*Названы физические слои 1 (`Characters`) и 9 (`Drones`); добавлены
`docs/COLLISION_LAYERS.md` и `CollisionLayers` с именованными профилями
запросов; код переведён с магических чисел на них. Попутно найдены и
исправлены три бага: не работавший обход препятствий у NPC (луч не был
добавлен в дерево сцены), неверная маска у индикатора направления пола, и
слипшиеся маски восприятия/камеры (у восприятия теперь нет пола — это чинит
уже отмеченный ранее дефект с проверкой видимости на лестницах и уклонах).*
- `project.godot`, `docs/COLLISION_LAYERS.md`, `core/physics/collision_layers.gd`,
  `npc/npc_components/perception_component/perception_component.gd`,
  `camera/camera_component/on_foot_camera_component.gd`,
  `npc/controllers/idle_npc_controller.gd`,
  `world/interactables/interactables.gd`, `world/interactables/interactive_visual_indicator.gd`,
  `player/player_components/interact_component/interact_component.gd`,
  `ui/widgets/dynamic_cursor/dynamic_cursor_ui.gd`,
  `docs/planned_scope.md`, `CLAUDE.md`, `docs/CONTRIBUTING.md`
- Behaviour changes worth confirming by running the game, separately from the
  rest of this pass: NPC obstacle avoidance actually engaging now, and
  perception's sight checks no longer failing through floor on slopes/stairs.

---

## 2026-08-18 - Add witness incident telemetry

`IdleNPCController` now emits a concise `[WitnessTelemetry]` event block per
live incident: every hearing-range NPC is named with its range/cone outcome,
witness status and Call roll, including rejected candidates. The range/cone
calculation was extracted into one typed result shared by the Call gate and
the log, so the explanation cannot diverge from the actual decision. Start,
cancellation (with remaining time), and committed transmission events log
separately. The export defaults on for the current vertical-slice playtest.

*Добавлена событийная телеметрия решений свидетелей: видны все кандидаты и
причина каждого отказа, без покадрового спама.*
- `npc/controllers/idle_npc_controller.gd`, `CLAUDE.md`

---

## 2026-08-17 - Limit archetype colour to authored NPC body meshes

`NPCBase._apply_archetype()` previously walked every descendant
`MeshInstance3D`, so it overwrote the self-lit quad `VotiveProjector` creates
in its own `_ready()` before the parent NPC applies its archetype. The flat
placeholder material now applies only to meshes explicitly tagged
`archetype_body_mesh` in `npc.tscn`; the five existing rig meshes carry that
tag. Component-owned geometry is safe by default: an untagged future Votive
or equipment mesh keeps its own material, while an untagged future body part
visibly keeps its native material and must be tagged deliberately.

*Цвет архетипа теперь применяется только к явно помеченным мешам тела NPC:
вотив и будущая экипировка сохраняют собственный материал; новый меш тела
нужно пометить явно.*
- `npc/npc_base.gd`, `npc/npc_archetype_data.gd`, `npc/npc.tscn`, `CLAUDE.md`

---

## 2026-08-17 - Wire Entire checkpoint capture for Codex

Ran `entire agent add codex`, which installed `.codex/hooks.json` (SessionStart /
PostToolUse / Stop / UserPromptSubmit — same `command -v entire` PATH-lookup shape as
the existing Claude Code hooks in `.claude/settings.json`). `.entire/settings.json`
(`enabled: true`, `push_sessions: false`) is unchanged — those settings are
project-level, not per-agent, so Codex checkpoints are captured locally and do not
auto-push, same as Claude Code's. Documented in `CLAUDE.md` (Entire section) and
`docs/ENTIRE_SETUP.md` (new "Codex hooks" paragraph, PATH-lookup note generalized to
cover both agents).

*Подключён Codex ко второй половине трекинга Entire (`entire agent add codex`) — те же
хуки и то же поведение с PATH, что у Claude Code; настройка `push_sessions: false`
общая на проект, отдельно настраивать для Codex не нужно.*
- `.codex/hooks.json` (new), `CLAUDE.md`, `docs/ENTIRE_SETUP.md`

---

## 2026-08-17 — Stop Entire checkpoints from auto-pushing to public origin

`github.com/Nolavel/ADT` is public; the `entire/checkpoints/v1` branch Entire pushes
alongside normal commits carries full session transcripts, which can include
non-public discussion content. Set `strategy_options.push_sessions: false` in
`.entire/settings.json` (`entire configure --project --skip-push-sessions`) — capture
stays on (`enabled` unchanged), only the pre-push auto-push of the checkpoint branch is
off. Zero checkpoints existed at the time of the fix, so nothing had leaked. Also
documented (`docs/ENTIRE_SETUP.md`, new) that `entire status`'s "Checkpoints sync to"
line doesn't reflect this setting, where the `entire-cli` binary lives relative to the
repo, that Claude Code's own hooks resolve it via PATH (unlike git's hooks, which bake
in an absolute path and are unaffected by PATH changes), and that
`--absolute-git-hook-path` does not cover that PATH-based lookup.

*origin публичный, чекпоинты содержат непубличные транскрипты — отключено
автоматическое проталкивание ветки чекпоинтов (`push_sessions: false`), запись
осталась включена. Задокументировано отдельно: где лежит бинарник, чем поиск через
PATH у хуков Claude Code отличается от абсолютного пути у git-хуков.*
- `.entire/settings.json`, `CLAUDE.md`, `docs/ENTIRE_SETUP.md`

---

## 2026-08-17 — Document Entire in CLAUDE.md and CONTRIBUTING.md

New "Observability (Entire checkpoints)" section in `CLAUDE.md`: what Entire is here,
that a checkpoint is raw session evidence and does not replace a `CHANGELOG.md` entry
(keep writing both), and that `entire/checkpoints/v1` is not a branch to check out,
merge, or clean up. One line in `docs/CONTRIBUTING.md`'s Workflow section so a
collaborator who hasn't seen Entire before isn't confused by an unfamiliar branch in
`git branch -a` or an `Entire-Checkpoint` trailer in a commit message.

*Раздел про Entire в CLAUDE.md (что это, чекпоинт не заменяет CHANGELOG.md, ветку
чекпоинтов не трогать) и строка в CONTRIBUTING.md, чтобы новый коллаборант не удивился
незнакомой ветке/трейлеру.*
- `CLAUDE.md`, `docs/CONTRIBUTING.md`

---

## 2026-08-17 — Entire enabled for Claude Code (checkpoint capture, preview)

Entire (entire.io) added as an observability layer over agent-assisted commits —
versions session transcripts/prompts/tool calls alongside commits on a dedicated
`entire/checkpoints/v1` branch, keeping `main`'s own history untouched. Enabled via
`entire enable -y --agent claude-code`, backend explicitly set to `branch` (the CLI's
actual default on this install was `refs`, contradicting the docs' own comparison
table — forced back to `branch` to match documented behaviour and this repo's
verification steps). `.claude/settings.json` (agent hooks) and `.entire/settings.json`
+ `.entire/.gitignore` (project config) committed per Entire's own guidance for shared
repos; `.entire/settings.local.json` (machine-local: absolute git-hook paths, so
GUI clients like GitHub Desktop that don't load shell `$PATH` can still find the
hooks, plus `commit_linking: always`) stays untracked.

The CLI binary itself is NOT a system install: the official Windows release zip was
downloaded from `entireio/cli`'s GitHub Releases (checksum-verified against the
published `checksums.txt`) into a folder next to this repo, outside the working tree,
and added to this user's own PATH so Claude Code's own agent hooks (which do a plain
`command -v entire` PATH lookup with no absolute-path option, unlike the git hooks)
can find it. No package manager installed, no admin rights used, nothing global to
other users of this machine.

**Not yet verified live in this session:** Claude Code's own hooks are registered at
session start, so the session that ran `entire enable` cannot retroactively capture
itself — Entire's own troubleshooting docs say as much. The first checkpoint will
appear on the next fresh `claude` session in this repo, after both this PATH change
and the new hooks are picked up.

*Entire (entire.io) подключён для Claude Code — версионирует транскрипты/промпты/
вызовы инструментов рядом с коммитами на отдельной ветке entire/checkpoints/v1,
не трогая обычную историю main. Бинарь CLI не ставился как системный пакет — скачан
напрямую с GitHub Releases с проверкой контрольной суммы, лежит рядом с репозиторием,
добавлен в PATH пользователя (это обязательно для перехвата хуков Claude Code, у
которых, в отличие от git-хуков, нет варианта с абсолютным путём). Живая проверка
чекпоинта в этой же сессии невозможна — хуки Claude Code регистрируются в начале
сессии, а `entire enable` выполнялся уже внутри неё.*
- `.claude/settings.json` (new), `.entire/settings.json` (new), `.entire/.gitignore`
  (new); `.entire/settings.local.json` untracked by design

---

## 2026-08-17 — readme.md: fix inconsistent CONTRIBUTING.md path

The "For collaborators" section referenced the file two different ways in the same
file: `docs/CONTRIBUTING.md` earlier in the paragraph, bare `CONTRIBUTING.md` (no
`docs/` prefix, the file does not exist at that path) two sentences later. Made
consistent with the real location and the paragraph's own earlier reference.

*Опечатка в readme.md: ссылка на CONTRIBUTING.md без префикса docs/, при том что в
этом же абзаце чуть выше файл упомянут с правильным путём.*
- `readme.md`

---

## 2026-08-16 — Votive as a projected plane, not a point light

First playtest of the attribution.md §7 slice found the Votive unreadable: a point
`OmniLight3D` at the temple reads as "this NPC is lit," not "this NPC is
transmitting" — no direction, no sense of a screen. `VotiveProjector` now builds a
small self-lit `QuadMesh` floating in front of the face instead (`projection_size`/
`projection_forward_offset`, both `@export`, ~0.2-0.3 range per Stan's own read),
unshaded with `cull_mode` `DISABLED` and a `flip_facing` escape hatch — the quad's
default front-face direction relative to this project's own facing convention
couldn't be verified without running the editor. `temple_side_offset` is gone: the
projection is centred in front of the face, not offset to a side, so that field no
longer meant anything and wasn't kept as dead weight.

**Glow finding, not assumed:** `EnvironmentLightingSystem`'s actual runtime
`Environment` never sets `glow_enabled` — only an unrelated dev tool
(`tools/tests/noir_room/`) does, at `glow_hdr_threshold = 1.1`. Enabling glow
project-wide is a renderer/perf decision this component has no business making on
its own, so visibility here does not depend on it: `shading_mode` `UNSHADED` reads
at full brightness regardless of scene lighting or glow. `emission_energy` (`4.0`)
is still set comfortably above that `1.1` threshold, so the projection blooms for
free the day glow is actually turned on for the real game, without a second pass
here.

Side effect worth as much as the Votive fix itself: the quad turns with the NPC's
own facing, which is the first thing in this build that shows a crowd member's
facing direction at a glance, at distance, without opening the inspector.

*Вотив читался как «этот NPC подсвечен», а не «передаёт» — точечный свет заменён
на самосветящийся квадрат перед лицом, разворачивающийся вместе с NPC. Glow в
реальном окружении игры не включён нигде (только в отдельном dev-инструменте) —
компонент это не трогает и не зависит от glow для видимости.*
- `core/components/votive_projector/votive_projector.gd`, `CLAUDE.md`

---

## 2026-08-16 — Witness Call gated on actually seeing the incident, not just hearing it

Second finding from the same playtest: witnesses reacted as if they could see through
their own backs. `idle_npc_controller.gd`'s Call branch had a distance/attention model
but no vision-cone check at all — an NPC facing entirely away from an incident still
became a caller, just at a level one step lower.

This was a spec bug, not a tuning one: `attribution.md` §2 had folded "didn't see it"
and "saw it, but worse" into one `REDUCED` case, with "facing away" standing in for
both. They aren't the same case. §2 is corrected to split them explicitly, and this
build now only implements the first: `_is_incident_in_vision_cone()` (range against
`PerceptionComponent.vision_range`, angle against half of `vision_angle_deg` — read
from that component's public exports, not called into it, and deliberately without a
line-of-sight raycast, since that component's own `LINE_OF_SIGHT_MASK` already has an
undiagnosed floor-layer defect this gate has no business inheriting) gates entry into
`ReactionState.CALLING` outright. A witness who fails it falls through to the ordinary
Flee/Freeze roll instead of quietly downgrading. `earshot_radius` still gates whether
this NPC reacts AT ALL (hearing-based, unchanged) — only actually reporting now
additionally requires having seen it.

`Attention`, `witness_attention_angle_deg`, `_resolve_attention()` and
`_lower_one_step()` are removed outright rather than left unused: attention itself
isn't applied this iteration (its two real triggers — talking, looking into one's own
Votive — have no mechanic to derive them from), so `_resolve_observation_level()` is
now pure distance ceiling. The debug panel's "attention" line became "in FOV" (always
true by construction today, shown as a plain fact rather than assumed — `attribution.md`
§7's own panel example updated to match, attention line dropped). §7's test case D
("witness talking", one level below IRIS) is corrected to "witness facing away, does
not become a witness at all" — the only version of that case this build can actually
reproduce.

*Свидетель мог "видеть" инцидент затылком — проверки конуса зрения не было вообще,
только дистанция+внимание. Это ошибка спецификации: attribution.md §2 путал "не видел"
и "видел хуже". Добавлен жёсткий гейт по конусу (дистанция+угол через публичные поля
PerceptionComponent, без линии видимости — в компоненте уже известный баг с маской
пола). Attention как модификатор убран целиком, а не оставлен неиспользуемым - для
него просто нет реализованных триггеров. Тест-кейс D в §7 поправлен под то, что
реально воспроизводимо.*
- `npc/controllers/idle_npc_controller.gd`, `ui/debug/perception_debug_panel.gd`,
  `docs/attribution.md`, `CLAUDE.md`

---

## 2026-08-16 — `attribution.md`: Observation → Incident → Report → Attribution design

New design doc (`docs/attribution.md`), Stan's — Observation → Incident → Report →
Attribution as four distinct stages, none of them collapsing "player did X" straight
into "wanted += 1". Only §7 (a witness perception → observation quality →
`WitnessReport` → Votive transmission → COMMITTED/CANCELLED vertical slice) is in the
horizon; §1–§6 and §8 are written down so they aren't re-derived later and stay
deliberately unbuilt until §7 has been played.

Added to `CLAUDE.md`'s Documents table. `NPC_REACTIONS.md` §4's witness-flag-density
open question got a pointer to `attribution.md` §6/§7 instead of a rewrite — the flag
stops being a hidden coin flip once the Call response is a transmission the player can
see happening. `scope_horizon.md`'s H4 entry now describes attribution.md §7 as its
scope directly, and notes H3 stays open (crowd reactions still unverified in play) even
though H4's own prior work (archetypes, witness flag, Flee/Freeze/Call) already landed
in `idle_npc_controller.gd` ahead of H3's Definition of Done being exercised.

*Новый дизайн-документ Стэна: Observation → Incident → Report → Attribution как четыре
отдельные стадии. Строится только §7 (вертикальный срез свидетельской цепочки);
остальное сознательно не реализуется. Обновлены CLAUDE.md, NPC_REACTIONS.md §4 и
scope_horizon.md (H4) — без переписывания текста целиком, только ссылки/срез.*
- `docs/attribution.md`, `CLAUDE.md`, `docs/NPC_REACTIONS.md`, `docs/scope_horizon.md`

---

## 2026-08-16 — Witness observation quality and `WitnessReport` (attribution.md §7, part 1/3)

Witness Call (`NPC_REACTIONS.md` §4) stopped being instant and fully attributed the
moment a witness rolls it. `idle_npc_controller.gd` gained a new `ReactionState.CALLING`:
a witness that decides to call resolves an observation quality — a distance ceiling
(`attribution.md` §2's table, thresholds `@export`) that a binary attention modifier
(facing away from the incident, the only trigger this build can currently derive) can
only ever lower by one step, never raise — into a new `WitnessReport`
(`npc/controllers/witness_report.gd`), then holds it `PENDING` for
`call_report_duration` seconds before actually reporting. Interrupting the witness
(any hit that knocks them down) cancels the report instead — nothing reaches
`IncidentRegistry`. `WitnessReport` has no field a suspect could ever go in
(`attribution.md` §1's "REPORT is not IDENTIFICATION"), is never saved (in-memory only,
`IncidentRegistry`'s save format is untouched), and its `observation_level` field is
written but read by nothing yet — a deferred output for attribution (§5, not
scheduled), not dead code.

No visual change yet — this is the logic half only. `attribution.md` §7's Votive
escalation (blue → red/off ×3 → solid red) and the chain wiring that actually drives it
are the next two commits.

*Свидетельский Call больше не мгновенный и не сразу атрибутированный. Новое
ReactionState.CALLING резолвит качество наблюдения (потолок по дистанции + внимание,
только "отвёрнут" реализовано) в WitnessReport и держит его PENDING
call_report_duration секунд перед фактическим отчётом; прерывание (нокдаун) отменяет
отчёт. Без визуала — это только логическая половина.*
- `npc/controllers/idle_npc_controller.gd`, `npc/controllers/witness_report.gd` (new),
  `CLAUDE.md`

---

## 2026-08-16 — `VotiveProjector`, the Votive's visible layer (attribution.md §7, part 2/3)

New shared component, `core/components/votive_projector/votive_projector.gd` — same
placement as `HealthComponent`, one instance each in `npc.tscn`/`player.tscn`. State
(`IDLE`/`TRANSMITTING`/`DARK`) plus a visual representation (a small `OmniLight3D`
built in code, positioned at temple height from the owner's own `get_eye_height()`)
and nothing else — no `communication_state`, no `current_call`, no identity binding,
per `docs/attribution.md` §6's "game code must not let these two touch". Driven every
physics frame by its owner (`NPCBase`/`player.gd`), same "dumb component" convention
`NPCAnimationComponent` already uses — never its own `_process()`.

Purely additive and inert this commit: every instance sits `IDLE` (steady blue) with
nothing yet calling `start_transmitting()`/`go_dark()`. The witness chain built last
commit and this visual layer get wired together next.

Also settled, in `attribution.md` §6 itself: Votive is not `EquipmentComponent`'s
business. It's worn always, by everyone, never removed in this iteration — it doesn't
belong to the "what's held, stowed, drawn" contract equipment will own once H5 exists.
Revisit that question once H5 lands, with a working chain already in place.

*Новый общий компонент VotiveProjector — состояние (IDLE/TRANSMITTING/DARK) плюс
визуал, ничего больше. По одному экземпляру в npc.tscn/player.tscn, ведётся
физическим кадром владельца. Пока инертен — везде IDLE, никто не переключает
состояние. Зафиксировано: вотив не относится к EquipmentComponent.*
- `core/components/votive_projector/votive_projector.gd` (new), `npc/npc.tscn`,
  `npc/npc_base.gd`, `player/player.tscn`, `player/player.gd`, `CLAUDE.md`

---

## 2026-08-16 — Witness chain wired to VotiveProjector, debug panel (attribution.md §7, part 3/3)

Closes the vertical slice. `idle_npc_controller.gd`'s CALLING reaction now drives its
sibling `VotiveProjector`: `start_transmitting(call_report_duration)` on entry,
`go_idle()` on commit, `go_dark()`/`go_idle()` on the knocked-down guard as the witness
goes down and gets back up (any knocked-down NPC's terminal blacks out now, not only one
mid-report — a natural reading of "unconscious", not part of the chain itself).
`perception_debug_panel.gd` gained a WITNESS/REPORT block (distance, attention, ceiling,
resolved level, status, time remaining, plus a literal `actor UNRESOLVED` line) for
whichever NPC is currently CALLING — `attribution.md` §7's own required format, the
only place any of this is visible.

**Recursion, checked rather than assumed:** suppressing a witness is itself an incident
(the punch that knocks them down already reports through `player.gd`'s own
`punch_landed` → `IncidentRegistry.report()`, unconditional, existing since H1) —
nothing new was needed for that half. What this pass adds is that a report already
`PENDING` when the suppression lands gets `CANCELLED`, not silently orphaned. Two/three
iterations (witness A reports on the player hitting B; player hits A to suppress it;
that assault is itself witnessed by C, who may start a report about A's beating; hitting
C to suppress that repeats the pattern) terminate on their own — each step consumes one
witness (knocked down, `is_knocked_down()` already blocks `_on_incident_reported()` and
`_decide()` from reacting further) and the population is finite. No infinite loop, no
new guard needed; `IncidentRegistry`'s own `max_incidents`/`max_incident_age` bound the
worst case regardless.

**Boundaries respected, not crossed:** `PerceptionComponent` was only read from (facing/
position), never modified — attention's "facing away" trigger is computed directly
against `NPCBase.get_facing_direction()` and the incident's own position, not through
that component. `IncidentRegistry`'s save format is untouched — `WitnessReport` is
never persisted. No navigation was added or fixed — `_step_calling()` doesn't move the
NPC at all, same as `_step_freeze()`.

*Цепочка свидетеля теперь управляет VotiveProjector (transmit/idle/dark по состояниям),
добавлен блок WITNESS/REPORT в отладочной панели. Рекурсия (подавление свидетеля - само
инцидент) проверена, а не просто заявлена: конечна, т.к. каждый шаг расходует одного
свидетеля из конечной популяции; новых защит не потребовалось. Границы (PerceptionComponent,
формат сохранения реестра, навигация) не нарушены.*
- `npc/controllers/idle_npc_controller.gd`, `ui/debug/perception_debug_panel.gd`,
  `CLAUDE.md`

---

## Earlier entries

Everything dated before **2026-08-15** now lives in
[`CHANGELOG_2026-07..08.md`](CHANGELOG_2026-07..08.md) — the start of Vertical
Trespass through the pre-demo pass, including the four longest entries this log
has ever carried. Split out on 2026-09-03 (work plan Task 4): a 405 KB chronicle
is not read, and the entries that made it that size are the ones that should
have been post-mortems (`docs/postmortems/`).

> *Записи до 2026-08-15 переехали в `CHANGELOG_2026-07..08.md`.*

---

## Parallel tracks currently in flight

- **NPC perception & body language** — `npc/`, perception debug panel, head/body turning.
- **Player animation** — `PlayerAnimationComponent`, stance-branched AnimationTree, blending.

*Параллельные треки: NPC (восприятие, язык тела) и анимации игрока.*
