# Brzezina

Spadasz do opuszczonej wsi. Pięć wampirzych rodów, dziesięciu władców. Pokonaj wszystkich w jednym polowaniu. Gra zawiera intensywne błyski światła.

## Uruchomienie

1. Sklonuj projekt albo rozpakuj cały ZIP. Pobierz [Godot 4.7.2 Standard](https://godotengine.org/download/archive/) dla swojego systemu. Wersja .NET nie jest potrzebna.
2. W menedżerze projektów wybierz **Importuj**, wskaż `project.godot` i poczekaj na import modeli. W edytorze naciśnij **F5**.
3. **Enter** rozpoczyna grę, **Esc** wstrzymuje. Gra działa offline. Nie potrzebujesz konta AI ani klucza API.

Masz `godot` w PATH? W katalogu z `project.godot` wykonaj:

```sh
godot --headless --path . --import
godot --path .
```

Na macOS zamiast `godot` możesz też użyć `/Applications/Godot.app/Contents/MacOS/Godot`. Gra zawiera sceny przemocy.

## Brzezina

- **Enter** lub kliknięcie: start bez wyposażenia. Od lądowania masz **12 sekund** na zebranie sprzętu. Biegnij przed siebie. Wampiry potrafią zeskoczyć z dachu i przeskoczyć niski mur.
- **WASD** i mysz: ruch i widok. **Shift**: sprint, **Spacja**: skok, **Q**: unik w kierunku ruchu. Bez kierunku skoczysz w przód. **Esc**: pauza. Litery ruchu i uniku odpowiadają położeniu klawiszy na klawiaturze QWERTY.
- **LPM**: atak, przytrzymaj, żeby powtarzać. **Rolka** przełącza zebrane bronie. Skróty **1–9**, **0**, **-**, **=**: Szabla, Kusza, Znak Świtu, Sierp Zmierzchu, Dzwon, Cierń, Wachlarz, Kometa, Oko Burzy, Półksiężyc, Latarnia, Korona.
- Szabla leży na wprost. Biegnij dalej po kuszę, a za niskim murem znajdziesz Znak Świtu. W całej wsi jest sześć miejsc z bronią. Po 45 sekundach w pustym miejscu pojawi się inna broń. Oddal się i wróć. Druga sztuka tego samego rodzaju odblokowuje nową właściwość, kolejne wzmacniają broń do **+7**.
- Po lądowaniu masz chwilę ciszy. Potem na ulice wchodzi 200 zombie. Po każdym z pierwszych dziewięciu pojedynków nadchodzą posiłki. Władca ma 12% szans zostawić kopię broni, która go pokonała. Żeby ją zdobyć, przebiegnij przez łup. Jeśli stoisz na nim, najpierw się odsuń.
- Po dziewiątym zwycięstwie podejdź do wrót kościoła i uderz w nie z bliska **LPM**. Pęd poniesie Cię do środka. Tam czeka ostatni władca. Nie musisz zdobyć wszystkich broni ani ulepszeń.
- **R** w menu otwiera księgę rodów. Porównaj herby na chorągwiach z herbem nad polem walki. Wystrzegaj się miraży, miażdżących ciosów, ciernistego pancerza, przyspieszenia rannych bestii i kradzieży życia.
- Każde zwycięstwo nad władcą przywraca do 35 punktów życia. Dziesiąte kończy grę od razu. **Enter** po wyniku: nowe polowanie od zera. **M** w pauzie lub po wyniku: menu główne.

## Jak działa polowanie

W [arsenal.gd](arsenal.gd) znajdziesz nazwy i efekty ulepszeń, w [dawn_drops.gd](dawn_drops.gd) miejsca i reguły zbierania. [vampire_pack.gd](vampire_pack.gd) prowadzi pojedynki, a [dawn_horde.gd](dawn_horde.gd) wysyła posiłki. Obie grupy korzystają z tej samej mapy przejść. Rozbicie wrót otwiera drogę także ścigającym.

Przykład zmiany: zamień miejscami dwa boczne znaleziska w `SITES`. Uruchom `check_drops.gd` i przejdź trasę w grze. Sprawdź, czy blask przedmiotu widać z drogi. Sam test odległości nie sprawdzi widoczności.

## Testy i homelab

Po imporcie zasobów sprawdź start, ochronę po lądowaniu, przegraną i pełne polowanie. Pozostałe skrypty sprawdzają zbieranie broni, ulepszenia, ruch wampirów, hordę i klątwy.

```sh
godot --headless --path . --fixed-fps 30 --quit-after 9000 --script res://check_dawn.gd -- --shots
godot --headless --path . --fixed-fps 30 --quit-after 9000 --script res://dawn_replay.gd -- --shots
godot --headless --path . --fixed-fps 30 --quit-after 9000 --script res://check_drops.gd -- --shots
godot --headless --path . --fixed-fps 30 --quit-after 9000 --script res://check_pack.gd -- --shots
godot --headless --path . --fixed-fps 30 --quit-after 9000 --script res://check_dawn_horde.gd -- --shots
godot --headless --path . --fixed-fps 30 --quit-after 9000 --script res://check_curses.gd -- --shots
```

Szukaj `DAWN: won`, `bosses=10` i `failed=0`. Samo zamknięcie procesu nie wystarcza. W homelabie wystarczy konto z odczytem repo. Po imporcie uruchom testy i zapisz wynik z wersją Godota i identyfikatorem commitu. Na maszynie z grafiką możesz też nagrać trasę:

```sh
godot --path . --fixed-fps 30 --write-movie ../lowy.avi --quit-after 9000 --script res://dawn_replay.gd -- --shots --film
ffmpeg -i ../lowy.avi -c:v libx264 -pix_fmt yuv420p -crf 21 -c:a aac -movflags +faststart ../lowy.mp4
```
