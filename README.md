# BattleBots (Roblox Studio + Rojo)

Совместный проект на Roblox Studio с синхронизацией кода через **Rojo** и контролем версий через **Git**.

## Быстрый старт (для обоих разработчиков)

1. **Установите Rokit** (менеджер инструментов Roblox, чтобы у обоих была одна версия Rojo):
   - Скачайте установщик со страницы релизов: https://github.com/rojo-rbx/rokit/releases
   - После установки перезапустите терминал и выполните в папке проекта:
     ```powershell
     rokit install
     ```
2. **Установите плагин Rojo в Roblox Studio:**
   - Выполните в терминале `rojo plugin install` (или установите плагин **Rojo** из Roblox Creator Store).
3. **Запустите синхронизацию:**
   ```powershell
   rojo serve
   ```
   Затем в Roblox Studio откройте плагин Rojo и нажмите **Connect**.

## Правила работы вдвоём (чтобы ничего не сломать)

1. Перед началом работы всегда обновляйте `main`:
   ```powershell
   git checkout main
   git pull
   ```
2. Создайте отдельную ветку под свою задачу:
   ```powershell
   git checkout -b feat/название-задачи
   ```
3. Перед тем как дать ИИ-агенту (Antigravity / Claude Code) большую задачу — сохраните рабочее состояние:
   ```powershell
   git add .
   git commit -m "wip: рабочая точка перед правками"
   ```
   Если агент что-то сломает, откатиться можно одной командой: `git restore .`.
4. Когда фича готова и проверена в Studio — запушьте ветку и откройте Pull Request на GitHub:
   ```powershell
   git push -u origin feat/название-задачи
   ```
5. Не редактируйте один и тот же `.luau` файл одновременно — делите задачи по разным модулям.
