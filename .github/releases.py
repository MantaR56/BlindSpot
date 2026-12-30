"""Publish the original Godot projects from the first-parent history."""
import re
import subprocess
import sys

def run(*args):
    return subprocess.check_output(args, text=True).strip()

notes = {
    "0.1.0": "Первый игровой прототип.",
    "0.2.0": "Тренировка в особняке, гости и задания.",
    "0.2.1": "Свободный обзор, зрители и штраф за прерванное задание.",
    "0.3.0": "Главное меню, лобби и сетевая дуэль.",
    "0.3.1": "Новые модели гостей, портреты и освещение.",
    "0.4.0": "Групповые беседы, шесть заданий и интерактивный план.",
    "0.5.0": "Перемещение снайпера вдоль фасада, оптика и силуэты.",
    "0.6.0": "Тренировка снайпера и звуки приёма.",
    "0.7.0": "Город за окнами, карточки подозреваемых и управление снайпером.",
    "0.7.1": "Громкость музыки и воспроизведение во время матча.",
    "0.8.0": "История раунда и повтор на плане.",
    "0.8.1": "Реванш со сменой ролей и статистика серии.",
    "0.8.2": "Направление прицела и трёхмерные повторы.",
    "0.8.3": "Видимые последствия выполнения заданий.",
    "0.8.4": "Личный журнал наблюдений снайпера.",
    "0.8.5": "Составные задания, время на осмотр и улучшенное прицеливание.",
    "0.8.6": "Допрос гостей и выбор ответов шпиона.",
    "0.8.7": "Жесты при выполнении заданий и поведение гостей в беседах.",
    "0.8.8": "Выбор от одной до шести цепочек заданий в лобби и таймер шпиона.",
    "0.8.9": "Допросы и детектор лжи\n\n- В лобби можно выбрать от 0 до 4 допросов, длительность 30, 45 или 60 секунд и до 4 проверок за допрос. Ложь NPC отключается отдельно.\n- Снайпер вызывает гостя через F10 и проверяет последний ответ через Enter. Результат виден в протоколе до конца разговора. Колесо мыши прокручивает ответы.\n- Обновиться нужно обоим игрокам. Сетевой протокол BSDB несовместим с 0.8.8.",
    "0.9.0": "Контрразведка и решение после допроса\n\n- У снайпера 10 секунд на решение. Пробел — обвинить, F10 — отпустить. Без выбора гость уходит.\n- G открывает панель. Снайпер проверяет пропуск через Enter или выставляет пост на 24 секунды клавишами 1–6. Шпион может один раз отвлечь охрану и гостей.\n- В Tab видны комната и время операции. Тренировка поддерживает новые действия.\n- Для сетевого матча обоим игрокам нужна версия 0.9.0 (BSDC).",
}

history = {}
for sha in run("git", "rev-list", "--first-parent", "--reverse", "HEAD").splitlines():
    files = run("git", "ls-tree", "--name-only", sha).splitlines()
    path = "project.godot" if "project.godot" in files else "README.md"
    if path not in files:
        continue
    text = run("git", "show", sha + ":" + path)
    if "config/version=" not in text and "README.md" in files:
        text = run("git", "show", sha + ":README.md")
    match = re.search(r'^(?:config/version="|# Blind Spot )(\d+\.\d+\.\d+)', text, re.M)
    if match and match[1] in notes:
        history[match[1]] = sha

if history.keys() != notes.keys():
    sys.exit("Missing versions: " + str(notes.keys() - history.keys()))

for version, sha in history.items():
    tag = "v" + version
    print(tag, sha, flush=True)
    if "--publish" not in sys.argv:
        continue
    if subprocess.run(["gh", "release", "view", tag], stdout=subprocess.DEVNULL).returncode == 0:
        continue
    if run("git", "tag", "--list", tag) and run("git", "rev-list", "-1", tag) != sha:
        sys.exit("Existing tag points elsewhere: " + tag)
    body = notes[version] + "\n\nСкачайте **Source code (zip)** и распакуйте архив. Откройте project.godot в Godot. Для сетевой игры используйте одинаковую версию."
    subprocess.run(["gh", "release", "create", tag, "--target", sha, "--title", "Blind Spot " + version,
                    "--notes", body, "--latest=" + str(version == next(reversed(notes))).lower()], check=True)
