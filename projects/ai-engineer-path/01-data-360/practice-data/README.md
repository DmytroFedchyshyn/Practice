# Practice data: магазин «Kava & Co»

Вигадані дані для міні-проєкту фази 1. Ціни в EUR, дати 2026 року.

| Файл | Що це | Куди |
| --- | --- | --- |
| `crm_contacts.csv` | 10 контактів «з CRM» | Імпорт у Contacts (Data Import Wizard), потім CRM connector |
| `shop_customers.csv` | 10 клієнтів «інтернет-магазину» | Data stream, Profile, ключ `customer_id`, Record Modified `last_modified` |
| `orders.csv` | 24 замовлення магазину | Data stream, Engagement, ключ `order_id`, дата події `order_date` |
| `faq/*.md` | Політики магазину (повернення, доставка, гарантія) | Неструктуровані дані для search index (урок 1.7) |

## Хто є в обох системах (для identity resolution, урок 1.4)

| CRM | Магазин | Чим відрізняються | Яке правило має склеїти |
| --- | --- | --- | --- |
| Olena Kovalenko | S-1001 | інший email, телефон в іншому форматі | fuzzy ім'я + exact прізвище + normalized телефон (перевір, чи нормалізація розуміє номер без коду країни) |
| Andrii Melnyk | S-1002 (Andriy) | email у верхньому регістрі, інший телефон | normalized email |
| Iryna Shevchenko | S-1003 (Shevchenko-Bondar) | інше прізвище, той самий email | email; прізвище вирішує reconciliation |
| Taras Bondarenko | S-1004 | телефон з пробілами | email або normalized телефон |
| Maria Petrenko | S-1005 | інший email; телефон сімейний | fuzzy ім'я + прізвище + телефон |
| Sofiia Tkachenko | S-1006 (Sofia) | інше написання імені | email |

**Пастка:** Maria і Oleh Petrenko в CRM мають спільний email і телефон. Правило «лише телефон» або «лише email» склеїть їх в одну людину. Це over-matching.

**Очікуваний результат:** 20 вихідних профілів (10 + 10) → **14 Unified Individual** (6 склеєних + 4 лише з CRM + 4 лише з магазину). Якщо вийшло 13, швидше за все, склеїлись Maria й Oleh.

## Очікувані значення для перевірки (урок 1.5)

LTV = сума замовлень без статусу `returned` (`processing` рахуємо).

| Клієнт магазину | LTV, EUR | Повернення |
| --- | --- | --- |
| S-1009 Halyna Oliinyk | 1208 | 0 |
| S-1003 Iryna Shevchenko-Bondar | 1012 | 0 |
| S-1007 Nadiia Hrytsenko | 953 | 0 |
| S-1001 Olena Kovalenko | 697 | 1 |
| S-1006 Sofia Tkachenko | 201 | 0 |
| S-1002 Andriy Melnyk | 153 | 0 |
| S-1004 Taras Bondarenko | 129 | 1 |
| S-1010 Roman Boiko | 72 | 0 |
| S-1005 Maria Petrenko | 24 | 1 |
| S-1008 Viktor Kravets | 24 | 1 |

Сегмент «клієнти з поверненнями» (урок 1.6): 4 людини. Сегмент VIP (LTV > 500): 4 людини, і Olena потрапляє в обидва: waterfall має лишити її лише у VIP.

## Тестові запити для пошукового індексу (урок 1.7)

- "How many days do I have to return a grinder?" → 14 днів, якщо не використовувалась.
- "Warranty on Barista Pro 2" → 2 роки, 3 з реєстрацією.
- "Is shipping free?" → так, від 100 EUR.
