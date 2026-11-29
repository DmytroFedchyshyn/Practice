# Exercises

Classic algorithms and Gang of Four design patterns in Apex, flows with flow tests, and Trailhead exercises. One Salesforce DX project; each topic is its own package directory, so you can deploy one topic without the others.

## Structure

```
algorithms/                       # package directory (default)
├── binary-search/                BinarySearch
├── breadth-first-search/         BreadthFirstSearcher
├── dijkstra/                     DijkstraGraphSearcher
├── quick-sort/                   QuickSort
├── selection-sort/               SelectionSort
└── recursion/
    ├── factorial/                FactorialCalculator, Countdown
    ├── square-tiling/            SquareTilingService (Euclid's GCD)
    └── valid-parentheses/        ParenthesesValidator

design-patterns/                  # package directory
├── creational/
│   ├── abstract-factory/         GUIFactory + macOS / Windows widget families
│   ├── builder/                  Car
│   ├── factory-method/           ShapeFactory → Circle, Rectangle, Square
│   └── singleton/
│       ├── configuration-manager/  ConfigurationManager + Configuration__c
│       └── logging-service/        Logger → LogEvent__e platform event → Log__c
└── structural/
    └── proxy/                    ImageProxy → HighResolutionImage

flows/                            # package directory
└── record-triggered-flow-test/   Contact_Default_Lead_Source (before-save) + its FlowTest

notes/                            # study notes, not deployed
└── agentblazer-legend-2026.md    Trailhead Agentblazer trail log

trailhead/                        # package directory
└── asynchronous-apex/
    ├── queueable-apex/           AddPrimaryContact
    └── apex-scheduler/           DailyLeadProcessor
```

The Singleton, Factory Method and Trailhead examples include `*Test` classes.

## Run it

Requires the [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli) and a Developer Edition or scratch org. Run the commands from this folder.

```bash
sf org login web --alias practice
sf project deploy start --source-dir design-patterns --target-org practice
sf apex run test --test-level RunLocalTests --target-org practice --wait 10
```

Swap `design-patterns` for `algorithms`, `flows` or `trailhead` to deploy another topic, or deploy everything with `sf project deploy start --target-org practice`.

`sf apex run test` runs only Apex tests. To run flow tests too, use the beta `sf logic run test`:

```bash
sf logic run test --test-category Apex --test-category Flow --synchronous --target-org practice
```

Formatting uses Prettier with the Apex plugin: `npm install`, then `npm run prettier`.
