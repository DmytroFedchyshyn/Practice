# Глосарій Data 360

| Термін | Простими словами | Урок |
| --- | --- | --- |
| Data 360 | Раніше Data Cloud. Платформа, що збирає дані клієнта з усіх систем в єдиний профіль | 1.1 |
| Credits | «Валюта» споживання: кожна операція витрачає кредити | 1.1 |
| Data stream | «Труба» від джерела до озера даних | 1.2 |
| Connector | Готове підключення до джерела (CRM, S3, Snowflake, Ingestion API) | 1.2 |
| Profile / Engagement / Other | Категорії стріму: хто людина / що і коли робила / довідники | 1.2 |
| Ingestion API | API, через яке зовнішня система сама шле дані (streaming або bulk) | 1.2 |
| Fully Qualified Key (FQK) | Ключ + кваліфікатор джерела, щоб однакові ID з різних систем не плутались | 1.2 |
| Zero-copy | Робота з даними у Snowflake/Databricks/BigQuery/Redshift без копіювання | 1.2 |
| Data federation | Zero-copy на вхід: Data 360 читає зовнішні таблиці | 1.2 |
| Data sharing | Zero-copy на вихід: Data 360 віддає дані назовні | 1.2 |
| DSO | Data Source Object: дані в момент надходження | 1.3 |
| DLO | Data Lake Object: збережені дані у форматі джерела (`__dll`) | 1.3 |
| DMO | Data Model Object: гармонізована модель (`__dlm`) | 1.3 |
| Customer 360 Data Model | Стандартна схема DMO (Individual, Contact Point, Sales Order...) | 1.3 |
| Individual | DMO «людина», центр моделі | 1.3 |
| Contact Point | Спосіб зв'язку: email, телефон, адреса | 1.3 |
| Party Identification | Зовнішній ідентифікатор (номер лояльності, ID у магазині) | 1.3 |
| Identity resolution | Склеювання записів однієї людини з різних джерел | 1.4 |
| Ruleset | Набір правил identity resolution | 1.4 |
| Match rule | Правило «це та сама людина?» (exact, normalized, fuzzy) | 1.4 |
| Reconciliation rule | Правило «яке значення взяти?» (last updated, most frequent, source priority) | 1.4 |
| Unified Individual | Склеєний профіль людини | 1.4 |
| Unified Link | Міст між єдиним профілем і вихідними записами | 1.4 |
| Consolidation rate | Наскільки сильно склеїлись записи | 1.4 |
| Data transform | Перетворення даних між DLO (batch або streaming) | 1.5 |
| Calculated insight (CI) | Метрика на SQL за розкладом (LTV, кількість замовлень) | 1.5 |
| Streaming insight | Метрика майже в реальному часі у часовому вікні | 1.5 |
| Measure / Dimension | Число, яке рахуємо / розріз, по якому рахуємо | 1.5 |
| Enrichment | Дані Data 360 на CRM-записі: copy fields або related lists | 1.5 |
| Segment | Аудиторія за правилами | 1.6 |
| Waterfall segment | Кілька сегментів з пріоритетом, людина лише в одному | 1.6 |
| Activation | Відправка сегмента в зовнішню систему | 1.6 |
| Activation target | Куди відправляємо (Marketing Cloud, реклама, S3) | 1.6 |
| Data action | Реакція на зміну даних: Platform Event, webhook, Marketing Cloud | 1.6 |
| UDMO | DMO для неструктурованих даних (документи) | 1.7 |
| Chunk | Шматок документа для пошуку | 1.7 |
| Search index | Індекс для пошуку: vector, hybrid, enriched | 1.7 |
| Retriever | Компонент, що шукає в індексі для промптів і агентів | 1.7 |
| Data graph | Заздалегідь зібраний JSON-вигляд профілю з пов'язаними даними | 1.7 |
| Einstein Studio | Місце для моделей: predictive кліками, BYOM, retrievers | 1.7 |
| BYOM | Bring Your Own Model: своя модель з SageMaker, Vertex AI, Databricks | 1.7 |
| Data space | Логічний розділ даних (бренд, регіон); через нього йде доступ до DMO | 1.8 |
| Data kit | Пакет конфігурації Data 360 для перенесення між org | 1.8 |
| Data Cloud One | Кілька org користуються одним Data 360 | 1.8 |
| Consent | Згода клієнта на контакт; активації мають її поважати | 1.8 |
