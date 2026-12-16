# Фаза 1. Data 360 + сертифікат Data 360 Consultant

Ціль: скласти іспит до кінця березня 2027 і мати в Developer Edition готові дані вигаданого магазину, на яких у фазі 3 працюватиме агент Agentforce.

## Іспит (офіційний гайд)

60 питань (+ до 5 без оцінки), 105 хвилин, прохідний бал 70%, $200 (перескладання $100), без передумов, онлайн або в центрі. Версія гайду: Spring '26. Перед реєстрацією перевір актуальний гайд: [Data 360 Consultant Exam Guide](https://help.salesforce.com/s/articleView?id=005298940&type=1).

| Домен | Вага | Уроки |
| --- | --- | --- |
| Solution Positioning | 14% | 1.1 |
| Data 360 Setup and Administration | 13% | 1.8 |
| Data Source Connection and Ingestion | 18% | 1.2, 1.5 (трансформації) |
| Harmonization and Unification | 17% | 1.3, 1.4 |
| Data Enhancements, Sharing, and Analysis | 18% | 1.5, 1.7 |
| Data Activations and Utilization | 20% | 1.6 |

Найважчі домени за вагою: активації (20%), ingestion і enhancements (по 18%).

## Уроки

| Крок | Тема | Тижні | Файл |
| --- | --- | --- | --- |
| 1.1 | Навіщо Data 360 | 1 | [lessons/1.1-why-data-360.md](lessons/1.1-why-data-360.md) |
| 1.2 | Підключення джерел і ingestion | 2–3 | [lessons/1.2-ingestion.md](lessons/1.2-ingestion.md) |
| 1.3 | Моделювання: DLO → DMO | 3–4 | [lessons/1.3-data-modeling.md](lessons/1.3-data-modeling.md) |
| 1.4 | Identity resolution | 5 | [lessons/1.4-identity-resolution.md](lessons/1.4-identity-resolution.md) |
| 1.5 | Трансформації, insights, enrichments, звіти | 6–7 | [lessons/1.5-transforms-insights.md](lessons/1.5-transforms-insights.md) |
| 1.6 | Сегменти, активації, data actions, flows | 8–9 | [lessons/1.6-segments-activations.md](lessons/1.6-segments-activations.md) |
| 1.7 | AI: неструктуровані дані, пошуковий індекс, Agentforce | 10 | [lessons/1.7-ai-and-unstructured.md](lessons/1.7-ai-and-unstructured.md) |
| 1.8 | Setup, права, data spaces, governance | 11 | [lessons/1.8-setup-governance.md](lessons/1.8-setup-governance.md) |
| 1.9 | Підготовка й іспит | 12–13 | [lessons/1.9-exam-prep.md](lessons/1.9-exam-prep.md) |

Також: [glossary.md](glossary.md) (терміни), [progress.md](progress.md) (трекер).

## Міні-проєкт фази

Магазин кавового обладнання «Kava & Co». Дані в [practice-data/](practice-data/README.md):

1. `crm_contacts.csv` імпортуєш у Contacts (це «CRM»).
2. `shop_customers.csv` і `orders.csv` завантажуєш як окремі джерела (це «інтернет-магазин»).
3. Частина людей є в обох системах з різним написанням: identity resolution має склеїти їх в один профіль.
4. `faq/` це документи для пошукового індексу, щоб агент потім відповідав з них.

Кожен урок додає до проєкту один шар. Наприкінці буде: єдиний профіль, LTV-insight, сегмент «клієнти з поверненнями» і пошуковий індекс FAQ.

## Офіційний трейл

[Prepare for your Salesforce Data 360 Consultant Certification](https://trailhead.salesforce.com/content/learn/trails/prepare-for-your-salesforce-data-360-consultant-exam) (~14 годин). Модулі розкладені по уроках у розділі «Офіційні матеріали».
