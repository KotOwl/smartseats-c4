# SmartSeats — модель C4

Лабораторна робота № 8 з дисципліни «Проєктування інформаційних систем» (НУ «Львівська політехніка», ІКНІ, каф. АСУ). Виконав студент гр. ОІ-32 Чорноус Станіслав.

## Структура

- `workspace.dsl` — модель C4 і подання мовою Structurizr DSL
- `docs/architecture` — опис архітектури (Markdown)
- `docs/adr` — архітектурні рішення ADR-01…ADR-04
- `diagrams` — експортовані діаграми (PNG, SVG) і файли draw.io

## Подання

| Ключ | Діаграма |
|---|---|
| `Context` | Системний контекст |
| `Containers` | Контейнери |
| `Components` | Компоненти контейнера API-сервер |
| `UC06` | Динамічна діаграма UC-06 «Оплатити замовлення» |
| `Deployment` | Розгортання, середовище Production |

## Запуск

Перевірка синтаксису (та сама команда виконується в GitHub Actions на кожен push):

```bash
docker run -it --rm -v "$PWD":/usr/local/structurizr structurizr/structurizr validate -workspace /usr/local/structurizr/workspace.dsl
```

Перегляд діаграм у браузері на http://localhost:8080:

```bash
docker run -it --rm -p 8080:8080 -v "$PWD":/usr/local/structurizr structurizr/structurizr local
```
