# Chem Space

**Open the website: https://callmeyuta.github.io/chem_space/**

Interactive chemistry lessons, from junior high to advanced university. Change a variable and watch the atoms,
the graph and the answer change with it. A sibling of RoboPhysics Lab, built with Flutter.

| Track | Lessons |
|---|---|
| Atoms & molecules | Build an atom · The periodic table & how to remember it · Shapes of molecules (VSEPR) · Orbitals of the hydrogen atom |
| Reactions | Balancing chemical equations · Moles & the limiting reactant · Reaction rate & activation energy · Equilibrium & Le Chatelier |
| Gases & heat | Melting, boiling & heating curves · The ideal gas law |
| Solutions & electrochemistry | Acids, bases & pH · Acid–base titration · Galvanic cells & Nernst |

Each lesson has a live lab, formulas, experiments to try, what the model leaves out, and practice questions with
random numbers. Some also have a commented Python example.

## Run it

```
flutter pub get
flutter run -d chrome        # or: -d windows
flutter test
flutter build web --release  # output in build/web
```

## Where things are

- `lib/chem/`: the chemistry itself (no drawing). Tested against textbook values in `test/chemistry_test.dart`.
- `lib/visualizers/`: the labs that draw it.
- `lib/data/topics.dart`: all lesson text, in learning order.
- `lib/practice/bank/`: practice questions.

## Add a lesson

1. Put the calculation in `lib/chem/chemistry.dart` and test it with a value from a textbook.
2. Write the lab in `lib/visualizers/`, returning a `LabLayout`.
3. Add a `Topic` to `lib/data/topics.dart`, including an honest list of assumptions.
4. Add at least two practice questions with the same topic id.

The tests then check the new lesson automatically: every slider at both ends, on desktop and phone sizes, and
every formula and question.
