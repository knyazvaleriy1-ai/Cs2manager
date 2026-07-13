# Публикация CS2 Manager 2026 в Steam

Пошаговый план: от экспорта билда до релиза.

## 1. Экспорт игры из Godot

1. В Godot: **Editor → Manage Export Templates → Download and Install**
   (шаблоны экспорта под вашу версию Godot).
2. **Project → Export → Add** → выберите **Windows Desktop** (главная платформа Steam).
   - Binary format: **64-bit**;
   - в разделе *Application* заполните: Product Name `CS2 Manager 2026`,
     Company Name `TARHUN STUDIO`, иконку (конвертируйте `icon.svg` в `.ico`).
3. Добавьте также **Linux** (для Steam Deck — важный плюс на ревью)
   и при желании **macOS**.
4. **Export Project** → папка `build/windows/CS2Manager2026.exe`.
   Рядом с exe появится `.pck` — это данные игры, он должен лежать рядом
   (или включите *Embed PCK*, чтобы был один файл).
5. Проверьте: сейвы создаются в `saves/` рядом с exe, свои базы — в `databases/`.

## 2. Steamworks (аккаунт разработчика)

1. Зарегистрируйтесь: https://partner.steamgames.com — Steamworks Distribution
   Agreement + единоразовый взнос **$100** за слот приложения (App Fee).
   Вернётся, если игра заработает $1000+.
2. После проверки аккаунта создайте приложение — получите **AppID**.
3. Заполните страницу магазина: описание (RU/EN), скриншоты 1920×1080
   (меню, вето, HUD матча, страница турнира), капсулы
   (заголовочная 920×430, малая 462×174), трейлер (желательно).
4. Важно: в названии и материалах не используйте товарные знаки Valve
   («Counter-Strike», логотипы CS2). «CS2» в названии — риск на ревью;
   безопасная альтернатива: *«CS Manager 2026»* или *«Esports Shooter Manager 2026»*.
   Названия турниров в игре уже искажены (BEAST, ESA, ROMA, FLTV) — это правильно.

## 3. Интеграция Steamworks SDK (по желанию, для ачивок/оверлея)

- Используйте **GodotSteam**: https://godotsteam.com — готовый форк/GDExtension.
  Проще всего: скачать **GodotSteam GDExtension**, положить в `addons/`,
  указать свой AppID в `steam_appid.txt`.
- Без интеграции игра тоже публикуется — Steam-функции просто не будут работать,
  оверлей обычно работает и так.

## 4. Загрузка билда (SteamPipe)

1. Скачайте **Steamworks SDK** → `tools/ContentBuilder`.
2. В `scripts/` создайте `app_build_<AppID>.vdf`:

```
"AppBuild"
{
    "AppID" "ВАШ_APPID"
    "Desc" "CS2 Manager 2026 v1.0.0"
    "ContentRoot" "..\\content\\"
    "BuildOutput" "..\\output\\"
    "Depots" { "ВАШ_DEPOTID" { "FileMapping" { "LocalPath" "*" "DepotPath" "." "recursive" "1" } } }
}
```

3. Скопируйте экспортированный билд в `content/`, запустите:
   `builder\steamcmd.exe +login ВАШ_ЛОГИН +run_app_build ..\scripts\app_build_XXXX.vdf +quit`
4. В Steamworks: **App Admin → Builds** → назначьте билд на ветку `default`.

## 5. Ревью и релиз

1. Пройдите **Store Page Review** (страница) и **Build Review** (билд) — Valve
   проверяет за 1–5 дней.
2. Минимум за 2 недели до релиза страница должна быть опубликована
   («Coming Soon»).
3. Нажмите **Release** — игра в Steam.

## Чек-лист перед релизом

- [ ] Игра запускается на чистой Windows без Godot (проверьте на другом ПК)
- [ ] Сейвы/загрузка работают из папки игры
- [ ] Realistic 2026 корректно ведёт себя без интернета (ошибка, не краш)
- [ ] Full-screen / windowed переключается (Alt+Enter в Godot работает из коробки)
- [ ] Название и арты не нарушают товарные знаки Valve
- [ ] Указан контент-рейтинг и заполнена анкета Steam
