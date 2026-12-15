# Raycast Jackpot · 🎰

<img src="assets/icon.png" align="right" width="124" alt="777">

**Spin 777** — горячая клавиша для автомата поверх рабочего стола macOS. Выпали три семёрки? Raycast запускает Confetti.

Одно нажатие — один автомат в случайном месте на мониторе под указателем. Можно нажимать подряд. Окна прозрачные, пропускают клики и сами исчезают через 3,6 секунды. В настройках расширения **777** можно менять **Machine Size** и **Sound** (включая **Mute**). Никаких ставок, аккаунтов или обращений к Telegram.

## Установка

Для macOS 13+ (Apple Silicon или Intel) с установленным [Raycast](https://www.raycast.com/). Публикация на GitHub, не в Raycast Store.

### Готовый релиз

1. Скачай `.rayext` и `.rayext.sha256` из [Releases](https://github.com/danosito/raycast-jackpot/releases/latest) в `Downloads`.
2. В Терминале укажи скачанную версию. `.rayext` — [zip-архив Raycast CLI](https://developers.raycast.com/information/developer-tools/cli#bundle), двойной клик не требуется:

```sh
cd ~/Downloads
file=raycast-jackpot-v1.0.0.rayext
shasum -a 256 -c "$file.sha256" && \
  unzip -o "$file" -d ~/.config/raycast/extensions/raycast-777
```

3. Перезапусти Raycast и найди **Spin 777**. Если команда не появилась или macOS не запустила локально подписанный плеер, используй сборку ниже. Архив не нотарифицирован Apple.
4. Выбери **Spin 777** → `⌘ K` → **Configure Command** → **Set Hotkey** → нажми `⌃ \`. Альтернатива: **Settings → Shortcuts**. [Инструкция Raycast](https://manual.raycast.com/command-aliases-and-hotkeys).

Для обновления повтори те же шаги с новым архивом. Если ты уже используешь `npm run dev`, обновляй проект из исходников, чтобы не смешать сборки.

### Из исходников

Нужны Raycast, Node.js (совместимый с `@raycast/api` 2.16.2, например 24 LTS), npm и Xcode Command Line Tools. Плеер собирается для архитектуры текущего Mac.

```sh
git clone https://github.com/danosito/raycast-jackpot.git
cd raycast-jackpot
npm ci
npm run dev
```

После `ready` можно остановить команду через `Ctrl+C`: [расширение останется в Raycast](https://developers.raycast.com/basics/create-your-first-extension). При изменениях Swift перезапусти сборку. `npm run build` собирает локальный вариант без наблюдения за изменениями. `npm run bundle` создаёт универсальный `.rayext` и SHA-256 в `dist/`. Ни одна из этих команд ничего не публикует.

```sh
npm test                    # TypeScript + 64 исхода, тайминги, границы и отрисовка
./assets/slots 176 0.18     # случайный запуск без Raycast UI
./assets/slots 176 0.18 64  # проверка 777 с настоящим Confetti
```

Аргументы плеера: размер в пунктах, громкость 0…1, необязательный результат 1…64. `SLOTS_TRACE=1` выводит позиции и количество одновременных окон в терминал. В команде Raycast принудительного выигрыша нет.

## Как устроено

- `src/spin.ts` — [no-view](https://developers.raycast.com/information/lifecycle) команда. Запускает `assets/slots` из [assetsPath](https://developers.raycast.com/api-reference/environment) и не ждёт конца анимации.
- `native/main.swift` — первый процесс показывает оверлеи, следующие передают ему запрос через локальный `CFMessagePort` и завершаются. После последнего окна плеер выгружается. Нет постоянно работающего сервиса.
- `native/Machine.swift` — пять общих PNG-атласов, независимые `CAKeyframeAnimation` на прозрачных `NSPanel`. Воспроизведение не требует Lottie, Python, FFmpeg или видеодекодеров.
- `native/Spin.swift` — разбор результата и выбор кадров по [SlotsDrawable.java](https://github.com/DrKLO/Telegram/blob/4a0740dc2a41e53bbb563eee9dafdcf3999bb8d7/TMessagesProj/src/main/java/org/telegram/ui/Components/SlotsDrawable.java). Вместо ответа сервера выбирается равновероятное число 1…64. Один начальный цикл (20 кадров), затем 180 кадров результата, 60 кадров/с. Тройки 1, 22, 43 и 64 включают лампу. Только 64 выбирает специальные семёрки из 03/09/15. Шанс 777 здесь — 1/64.
- У исходящего 🎰 в Telegram [ChatMessageCell](https://github.com/DrKLO/Telegram/blob/4a0740dc2a41e53bbb563eee9dafdcf3999bb8d7/TMessagesProj/src/main/java/org/telegram/ui/Cells/ChatMessageCell.java#L15423-L15434) регистрирует callback. Для 777 он вызывает [ChatActivity.onDiceFinished → startFireworks](https://github.com/DrKLO/Telegram/blob/4a0740dc2a41e53bbb563eee9dafdcf3999bb8d7/TMessagesProj/src/main/java/org/telegram/ui/ChatActivity.java#L43860-L43862). Это не часть графики стикера. Здесь на той же границе кадров (100/60 с) вызывается встроенный [raycast://confetti](https://manual.raycast.com/deeplinks), как в [1-Click Confetti](https://github.com/raycast/extensions/blob/main/extensions/1-click-confetti/src/common.tsx). Устанавливать его не нужно.
- `native/Sound.swift` — общий микшер с 12 голосами. При частых запусках громкость снижается, самые старые обычные звуки уступают место новым. Визуальные запуски не отменяются.

## Пересборка ресурсов (не нужна для установки)

Готовые PNG, тайминги и WAV лежат в `assets/`. В `artwork/tgs/` — предоставленные исходники `SlotMachineAnimated`; JSON из исходного манифеста извлекаются из TGS во временный каталог. `00.tgs` клиент не использует. В `tests/results.json` — предоставленная таблица результатов для сверки. Конвертация проверяет SHA-256 используемых TGS, обрезает пустые поля и хранит одинаковые кадры один раз.

Для конвертации нужны Python 3 с Pillow и NumPy, FFmpeg, Rust/Cargo. Использована фиксированная ревизия [tlottie](https://github.com/dkaraush/tlottie/tree/59164037c284f877c75b9b791d2cdd098b4352a9) из Telegram Android. Запускать из корня проекта:

```sh
git clone https://github.com/dkaraush/tlottie.git .build/renderer
git -C .build/renderer checkout 59164037c284f877c75b9b791d2cdd098b4352a9
cargo build --release --locked --manifest-path .build/renderer/Cargo.toml --features cli --bin tlottie-cli --target-dir .build/tlottie
python3 tools/render.py
python3 tools/audio.py
npm test && npm run build
```

## Лицензия и источники

Код этого неофициального расширения — **GPL-2.0-only**, см. [LICENSE](LICENSE). Логика слотов адаптирована с Java на Swift из Telegram Android (Telegram contributors, ревизия `4a0740d`); вместо чата используется локальный оверлей. Исходники для каждого релиза доступны под соответствующим тегом в [репозитории](https://github.com/danosito/raycast-jackpot/tags). Предоставленная графика `SlotMachineAnimated` и производные PNG — отдельные материалы Telegram, права принадлежат их правообладателям; GPL кода на них не распространяется. Проект не связан с Telegram или Raycast.

Звуки: [Casino Audio 1.1](https://kenney.nl/assets/casino-audio) — Kenney Vleugels, [CC0](audio/License.txt); [slot machine payout.wav](https://slapalert.com/sounds/slot-payout) — jack126guy, Freesound, CC0. Щелчки, ноты и мелодии собраны в `tools/audio.py`.
