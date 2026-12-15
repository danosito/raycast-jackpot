# Raycast Jackpot · 🎰

<img src="assets/icon.png" align="right" width="124" alt="777">

**Spin 777** — горячая клавиша для автомата поверх рабочего стола macOS. При трёх семёрках по умолчанию запускается Raycast Confetti.

Одно нажатие — один автомат в случайном месте на мониторе под указателем. Можно нажимать подряд. Окна прозрачные, пропускают клики и сами исчезают через 3,6 секунды. В настройках расширения **777** можно менять **Machine Size** и **Sound** (включая **Mute**). Без ставок и обращений к Telegram.

## Скин и действие на 777

В **Settings → Extensions → 777** эти настройки независимы от звукового пака:

- **Machine Skin** → **Classic** или **Pink Glitter**. У розового автомата золотое сердечко, блестящий корпус и мерцающие блики. Барабаны и шансы те же.
- **On 777** → **Confetti** (по умолчанию) или **Research (7 Pi Sessions)**. Другие тройки только зажигают лампу и проигрывают звук.

**Research** вместо конфетти открывает отдельное окно iTerm2 с семью вкладками. **Каждый джекпот запускает семь новых потенциально платных сессий без дополнительного подтверждения.** На первом запуске macOS может запросить разрешение на управление iTerm2. Нужны iTerm2, Pi и настроенный `claude-bridge`. Используется `pi --provider claude-bridge --model claude-fable-5.2`; если провайдер регистрирует эту же модель через дефисы, выбирается `claude-fable-5-2`. Подмены провайдера нет.

Каждой вкладке выделяется свой рабочий каталог в `~/Raycast-Jackpot-Research/run.XXXXXXXX/` и передаётся задача с фразой `research until u get the answer`. Это отдельные рабочие папки, не песочницы. Остановить сессии можно в iTerm2. Автоматического перезапуска Pi нет. Вопросы взяты из [списка Clay](https://www.claymath.org/millennium-problems/): P против NP (два независимых подхода), гипотезы Ходжа, Римана, Бёрча — Суиннертона-Дайера, задача Янга — Миллса и уравнения Навье — Стокса. Решённая гипотеза Пуанкаре пропускается. Для задач с [заявленными доказательствами](https://www.claymath.org/news/millennium-prize-problems-update/) сначала проверяется статус.

Проверить семь команд и доступность модели **без запуска сессий**: `bash assets/research.sh --preview` из корня проекта.

## Звук

В **Settings → Extensions → 777 → Sound Pack** есть четыре варианта:

| Пак | Что звучит |
| --- | --- |
| **Gamblecore** · по умолчанию | «Let’s go gambling!» в начале серии, три щелчка, зуммер и «Aw, dang it!» на промахе. На тройке — «I can’t stop winning!», на 777 ещё и каскад монет. При частых нажатиях реплики разнесены во времени. |
| **Chaos** | Те же эффекты, но голос на каждом нажатии, даже если автоматы накладываются друг на друга. |
| **Arcade** | Вращение, щелчки и победные эффекты. Без голоса и зуммера проигрыша. |
| **Classic** | Оригинальный механический звук релиза 1.0, без реплик и зуммера. |

Референсы: [Gamblecore](https://www.youtube.com/watch?v=IPFiKEm-oNI) и [история мема от raxdflipnote](https://www.youtube.com/watch?v=KKi3kWrtfRU). В публичном архиве — собственные эффекты и роботизированные реплики, синтезированные заранее с помощью meSpeak. Оригинальные записи из видео не входят в репозиторий и не скачиваются при запуске.

**Свои звуки.** Положи в `~/.config/raycast-jackpot/sounds/` любые из файлов `go.wav`, `dang.wav`, `winning.wav`, `ticks.wav` (три щелчка) и `buzzer.wav`. WAV PCM, 24 000 Гц, моно, до 2 секунд. Удобные длины: 1,2 / 0,65 / 1,5 / 0,3 / 0,43 с соответственно. После закрытия текущих автоматов плеер подхватит их автоматически. Если файла нет или формат неверный, используется встроенный звук. Обновление расширения эту папку не трогает.

## Установка

Для macOS 13+ (Apple Silicon или Intel) с установленным [Raycast](https://www.raycast.com/). Публикация на GitHub, не в Raycast Store.

Скачай **`raycast-jackpot-v<версия>.zip`** из [Releases](https://github.com/danosito/raycast-jackpot/releases/latest), не GitHub **Source code (zip)**. Распакуй и перемести всю папку **Raycast-Jackpot** в домашний каталог (`⇧⌘ H` в Finder). Выбери **один** из вариантов ниже. Не распаковывай архив в `~/.config/raycast/extensions`: копирование файлов само по себе не регистрирует новую команду.

### Расширение с настройками

Открой Raycast, войди в аккаунт для команд разработчика и установи [Node.js 24 LTS](https://nodejs.org/) с npm. В Терминале:

```sh
cd ~/Raycast-Jackpot && npm ci && npm run dev:prebuilt
```

Дождись `ready — built extension successfully`. Открой Raycast и найди **Spin 777**. После появления команды нажми `Ctrl+C` в Терминале. [Команда `ray develop` импортирует расширение](https://developers.raycast.com/information/developer-tools/cli#development); держать Терминал открытым не нужно. Если уже пробовал распаковать версию 1.0, удалять файлы или хоткей не нужно.

Для смены звука открой **Settings → Extensions → 777** (выбери само расширение, не строку команды). Настройки **Machine Skin**, **On 777** и **Sound Pack** находятся вверху. Если видны только Sound и Machine Size, закрой настройки, выполни команду импорта выше и заново открой настройки.

### Без Node.js — Script Command

В Raycast открой **Settings → Script Commands → Add Script Directory** и выбери **`~/Raycast-Jackpot/scripts`**. [Raycast проиндексирует скрипт](https://manual.raycast.com/script-commands). Сохрани рядом папку `assets`. Это отдельный способ запуска без панели настроек расширения: размер, громкость, пак, скин и действие на 777 меняются в начале `scripts/spin-777.sh`.

### Хоткей и обновление

Выбери **Spin 777** → `⌘ K` → **Configure Command** → **Set Hotkey** (или **Update Hotkey**) → нажми `⌃ \`. Альтернатива: **Settings → Shortcuts**. [Инструкция Raycast](https://manual.raycast.com/command-aliases-and-hotkeys).

Для обновления замени папку новым релизом и повтори импорт тем же способом. Если macOS не запускает готовый плеер (локальная подпись без нотарификации Apple), собери его из исходников ниже.

### Из исходников

Нужны Raycast, Node.js (совместимый с `@raycast/api` 2.16.2, например 24 LTS), npm и Xcode Command Line Tools. Плеер собирается для архитектуры текущего Mac.

```sh
git clone https://github.com/danosito/raycast-jackpot.git
cd raycast-jackpot
npm ci
npm run dev
```

После `ready` можно остановить команду через `Ctrl+C`: [расширение останется в Raycast](https://developers.raycast.com/basics/create-your-first-extension). При изменениях Swift перезапусти сборку. `npm run build` собирает локальный вариант без наблюдения за изменениями. `npm run bundle` создаёт ZIP с импортируемым проектом, универсальным плеером и Script Command, а также SHA-256 в `dist/`. Ни одна из этих команд ничего не публикует.

```sh
npm test                    # TypeScript, 64 исхода, тайминги, отрисовка и все 4 звуковых пака
SLOTS_PREVIEW=1 npm test    # ещё и WAV-превью в .build/ без включения динамиков
./assets/slots 176 0.18     # случайный запуск без Raycast UI
./assets/slots 176 0.18 64  # проверка 777 с настоящим Confetti
./assets/slots 176 0 40 arcade pink confetti  # розовый скин, без звука и Research
```

Аргументы плеера: размер в пунктах, громкость 0…1, необязательный результат `1…64` или `random`, затем необязательные пак (`gamblecore`, `chaos`, `arcade`, `classic`), скин (`classic`, `pink`) и действие (`confetti`, `research`). `SLOTS_TRACE=1` выводит позиции и количество одновременных окон в терминал. В команде Raycast принудительного выигрыша нет.

## Как устроено

- `src/spin.ts` — [no-view](https://developers.raycast.com/information/lifecycle) команда. Запускает `assets/slots` из [assetsPath](https://developers.raycast.com/api-reference/environment) и не ждёт конца анимации.
- `native/main.swift` — первый процесс показывает оверлеи, следующие передают ему запрос через локальный `CFMessagePort` и завершаются. После последнего окна плеер выгружается. Нет постоянно работающего сервиса.
- `native/Machine.swift` — пять общих PNG-атласов, независимые `CAKeyframeAnimation` на прозрачных `NSPanel`. Воспроизведение не требует Lottie, Python, FFmpeg или видеодекодеров.
- `native/Spin.swift` — разбор результата и выбор кадров по [SlotsDrawable.java](https://github.com/DrKLO/Telegram/blob/4a0740dc2a41e53bbb563eee9dafdcf3999bb8d7/TMessagesProj/src/main/java/org/telegram/ui/Components/SlotsDrawable.java). Вместо ответа сервера выбирается равновероятное число 1…64. Один начальный цикл (20 кадров), затем 180 кадров результата, 60 кадров/с. Тройки 1, 22, 43 и 64 включают лампу. Только 64 выбирает специальные семёрки из 03/09/15. Шанс 777 здесь — 1/64.
- У исходящего 🎰 в Telegram [ChatMessageCell](https://github.com/DrKLO/Telegram/blob/4a0740dc2a41e53bbb563eee9dafdcf3999bb8d7/TMessagesProj/src/main/java/org/telegram/ui/Cells/ChatMessageCell.java#L15423-L15434) регистрирует callback. Для 777 он вызывает [ChatActivity.onDiceFinished → startFireworks](https://github.com/DrKLO/Telegram/blob/4a0740dc2a41e53bbb563eee9dafdcf3999bb8d7/TMessagesProj/src/main/java/org/telegram/ui/ChatActivity.java#L43860-L43862). Это не часть графики стикера. Здесь на той же границе кадров (100/60 с) по умолчанию вызывается встроенный [raycast://confetti](https://manual.raycast.com/deeplinks), как в [1-Click Confetti](https://github.com/raycast/extensions/blob/main/extensions/1-click-confetti/src/common.tsx). Устанавливать его не нужно.
- `native/Sound.swift` — общий микшер с 12 голосами. При частых запусках громкость снижается, самые старые обычные звуки уступают место новым. Визуальные запуски не отменяются.

## Пересборка ресурсов (не нужна для установки)

Готовые PNG, тайминги и WAV лежат в `assets/`. В `artwork/tgs/` — предоставленные исходники `SlotMachineAnimated`; JSON из исходного манифеста извлекаются из TGS во временный каталог. `00.tgs` клиент не использует. В `tests/results.json` — предоставленная таблица результатов для сверки. Конвертация проверяет SHA-256 используемых TGS, обрезает пустые поля и хранит одинаковые кадры один раз.

Для конвертации нужны Python 3 с Pillow и NumPy, FFmpeg, Rust/Cargo. Использована фиксированная ревизия [tlottie](https://github.com/dkaraush/tlottie/tree/59164037c284f877c75b9b791d2cdd098b4352a9) из Telegram Android. Запускать из корня проекта:

```sh
git clone https://github.com/dkaraush/tlottie.git .build/renderer
git -C .build/renderer checkout 59164037c284f877c75b9b791d2cdd098b4352a9
cargo build --release --locked --manifest-path .build/renderer/Cargo.toml --features cli --bin tlottie-cli --target-dir .build/tlottie
python3 tools/render.py
python3 tools/pink.py
python3 tools/audio.py
npm install --prefix .build/speech --ignore-scripts mespeak@2.0.2
python3 tools/gamblecore.py
npm test && npm run build
```

## Лицензия и источники

Код этого неофициального расширения — **GPL-2.0-only**, см. [LICENSE](LICENSE). Логика слотов адаптирована с Java на Swift из Telegram Android (Telegram contributors, ревизия `4a0740d`); вместо чата используется локальный оверлей. Исходники для каждого релиза доступны под соответствующим тегом в [репозитории](https://github.com/danosito/raycast-jackpot/tags). Предоставленная графика `SlotMachineAnimated` и производные PNG — отдельные материалы Telegram, права принадлежат их правообладателям; GPL кода на них не распространяется. Проект не связан с Telegram или Raycast.

Звуки: [Casino Audio 1.1](https://kenney.nl/assets/casino-audio) — Kenney Vleugels, [CC0](audio/License.txt); [slot machine payout.wav](https://slapalert.com/sounds/slot-payout) — jack126guy, Freesound, CC0. Щелчки, ноты и мелодии собраны в `tools/audio.py` и `tools/gamblecore.py`.
