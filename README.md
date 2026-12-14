# Snake Game - 32-bit x86 MASM

Computer Architecture 26EEC5303 Snake game using 32-bit x86 MASM and Irvine32.

## Features

- Main menu with Easy, Normal and Hard difficulty.
- 3-2-1 countdown before every round.
- Normal food, golden food (3x points), timed bonus and poison items, and optional fixed obstacles.
- Pause menu (Resume, Restart, Quit to menu) and an R key to play again after game over.
- Game-over stats screen with a NEW HIGH SCORE message and a saved high score.
- Sound effects and looping background music using the Win32 Beep function.
- Direction-aware head: the head changes with the direction of travel.
- Snake color themes: Green, Rainbow and Blue.
- Death flash: the snake flashes red three times when it dies.
- Cartoon look made only from plain ASCII characters and colors.

## Requirements

- Visual Studio 2026 (toolset v145) is required, or retarget the project for another installed Visual Studio version: right-click the project, choose Properties, open General, and change Platform Toolset.
- Irvine32 is bundled in the Irvine folder (C:\Irvine is used only as a fallback).

## Build and run

1. Open Project.sln.
2. Choose Debug and Win32.
3. Press Ctrl+F5 to build and run.

The Irvine32 library files are bundled in the Irvine folder, so the project builds on any laptop with Visual Studio and the C++ desktop workload, even without C:\Irvine.

## Build and run from the command line

Open "Developer Command Prompt for VS" (a plain cmd window does not have msbuild), then:

```
cd /d <folder that contains Project.sln>
msbuild Project.sln /t:Rebuild /p:Configuration=Release /p:Platform=Win32
Release\Project.exe
```

The project uses the Visual Studio 2026 toolset (v145). With Visual Studio 2022, add /p:PlatformToolset=v143 to the msbuild line, or accept "Retarget" when opening the solution. Run the game in Windows Terminal so the fruit emoji display correctly.

## Files

The backend folder holds the snake engine, game rules and sound with their tests. The frontend folder holds drawing, keyboard input, the main loop and their tests. SnakeDefs.inc stays at the repository root as the shared contract.

- SnakeDefs.inc - shared contract. Used by the whole team.
- backend\Snake.asm - Member 1 owns the snake engine.
- backend\TestSnake.asm - Member 1 owns the snake-engine unit tests.
- frontend\Display.asm - Member 1 owns drawing and display.
- frontend\TestDisplay.asm - Member 1 owns the visual display tests.
- backend\Game.asm - Member 2 owns game rules, difficulty, obstacles, food and special items, and high-score handling.
- backend\Sound.asm - sound effects and background music. It must stay included in every build.
- frontend\Input.asm - Member 2 owns keyboard input, menus and the pause menu.
- frontend\Main.asm - Member 2 owns the real main loop and entry point.
- backend\TestGame.asm - Member 2 owns the game-rule unit tests.
- frontend\TestInput.asm - Member 2 owns the keyboard input test.
- docs\TestCases.txt - test plan with expected results.
- Irvine\ - bundled copy of the Irvine32 library (Irvine32.inc, Irvine32.lib, SmallWin.inc, VirtualKeys.inc, Macros.inc, Kernel32.Lib, User32.Lib).
- highscore.dat is created next to the running program.

## Tests

For each test file, temporarily set Excluded From Build to No for that test file and set Excluded From Build to Yes for Main.asm. Build and run the test file. There can only be one main in the build. Restore the final settings afterward: every test file is excluded in Debug and Release, and Main.asm is included. Sound.asm is never excluded.

TestGame.asm resets obstacleCount, foodType and specialType after every InitGame call, so its results do not depend on the random board.

## Controls

Main menu:
- ENTER: play
- 1, 2, 3: choose Easy, Normal or Hard
- O: turn obstacles on or off
- T = change snake color (Green / Rainbow / Blue)
- ESC: quit

During play:
- Arrow keys or WASD: move
- P: open the pause menu
- M: turn the background music on or off
- ESC: quit the game and return to the menu (the high score is saved)

Pause menu:
- Up/Down arrows or W/S: move the selection
- ENTER: choose Resume, Restart or Quit to menu
- P or ESC: resume

Game over:
- ENTER or R: play again
- ESC: back to the menu

## Game rules

Difficulty sets the move delay. The delay shrinks every level and never goes below 50 ms.

| Difficulty | Start delay | Faster per level |
| --- | --- | --- |
| Easy | 200 ms | 10 ms |
| Normal | 150 ms | 15 ms |
| Hard | 100 ms | 12 ms |

Food and items:
- Apple/orange = normal food, lemon = golden food (3x), cherries/blueberries pulsing = bonus, mushroom/skull flickering = poison.
- Fruit graphics use emoji and need Windows Terminal.
- Every third food eaten, a timed special item appears for 6 seconds and blinks in its last 2 seconds, worth 50 points times the level for bonus or subtracting 20 points for poison (never below 0).
  - Special items do not grow the snake and do not count toward levels.
- The level goes up every 5 normal or golden foods.
- Obstacles (eight fixed gray blocks) appear only when the Obstacles option is On; it does not depend on the difficulty; the three rows around the snake's start row stay clear. Hitting an obstacle, a wall or your own body ends the game.

## Score file

The game creates highscore.dat next to where the program runs. Visual Studio uses the project folder as the working directory.
