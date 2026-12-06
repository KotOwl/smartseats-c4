workspace "SmartSeats" "Модель C4 системи бронювання SmartSeats (ЛР № 8)" {

    !impliedRelationships false

    // документація й архітектурні рішення з папки docs
    !docs docs/architecture
    !adrs docs/adr

    model {
        // Особи - основні актори ЛР № 6
        client = person "Клієнт" "Шукає події, бронює й оплачує місця, отримує квитки"
        admin = person "Адміністратор" "Налаштовує зали, події й тарифи, переглядає аналітику"
        manager = person "Менеджер з продажу" "Блокує службові місця, оформлює групові замовлення"

        // Зовнішні системи - другорядні актори ЛР № 6 і зовнішні інтерфейси ЛР № 1
        payGw = softwareSystem "Платіжний шлюз" "Проводить оплату й повернення коштів (емулятор)" "External"
        notify = softwareSystem "Сервіс сповіщень" "Доставляє квитки й повідомлення електронною поштою та push" "External"
        maps = softwareSystem "Картографічний сервіс" "Показує розташування закладу на карті міста" "External"

        ss = softwareSystem "SmartSeats" "Бронювання місць на візуальній карті залу з динамічним ціноутворенням" {
            web = container "Веб-застосунок" "Каталог, карта залу, бронювання й оплата, кабінет клієнта, панелі адміністратора й менеджера" "TypeScript, React (SPA)" "Browser"
            api = container "API-сервер" "REST API і WebSocket: логіка прецедентів, утримання місць, ціни, автентифікація" "Python, Django REST Framework, Channels" {
                group "Шар представлення" {
                    authC = component "Автентифікація JWT" "Видає й перевіряє токени, перевіряє роль (UC-01)" "DRF, SimpleJWT"
                    bookingV = component "API бронювання" "Карта місць, ціни, бронювання (UC-03, UC-04)" "DRF ViewSet"
                    paymentV = component "API оплати" "Оплата, квитки, скасування (UC-06–UC-08)" "DRF ViewSet"
                    adminV = component "API адміністрування" "Зали, події, імпорт, блокування, аналітика (UC-10–UC-13)" "DRF ViewSet"
                    wsC = component "WebSocket-споживач" "Передає зміни статусів місць відкритим картам залу (FR-05)" "Django Channels"
                }
                group "Шар застосунку й домену" {
                    bookingS = component "Керування бронюванням" "Перевірка доступності, утримання, створення замовлення (UC-04)" "Python-модуль"
                    payS = component "Керування оплатою" "Оплата, видача квитків, звільнення прострочених (UC-06)" "Python-модуль"
                    priceS = component "Сервіс ціноутворення" "Динамічна ціна в межах 70–200 % базової (UC-05)" "Python-модуль"
                    adminS = component "Сервіс адміністрування" "Налаштування залів і подій, імпорт CSV/JSON, аналітика (UC-10–UC-13)" "Python-модуль"
                }
                group "Шар інфраструктури" {
                    repos = component "Репозиторії MySQL" "Реалізують ІРепозиторійПодій, ІРепозиторійЗамовлень, ІРепозиторійПоказників (патерн Repository)" "Django ORM"
                    payA = component "Адаптер платіжного шлюзу" "Реалізує ІПлатіжнийШлюз (патерн Adapter)" "Python, httpx"
                    evA = component "Адаптер подій" "Реалізує ІСповіщення й ІКаналСтатусів: ставить задачі, публікує статуси (патерн Adapter)" "Celery client, channels-redis"
                }
            }
            worker = container "Фоновий обробник" "Знімає прострочені утримання, перераховує ціни й показники, надсилає сповіщення з повторами" "Python, Celery (worker + beat)"
            redis = container "Брокер повідомлень" "Черга задач і канал подій зі статусами місць" "Redis 7" "Queue"
            db = container "База даних smartseats" "11 таблиць ЛР4: користувачі, зали, події, статуси й ціни місць, замовлення, квитки, попит, список очікування" "MySQL 8.4" "Database"
        }

        // Рівень 1 - системний контекст (без технологій)
        client -> ss "Шукає події, бронює й оплачує місця, скасовує бронювання"
        admin -> ss "Налаштовує зали й події, переглядає аналітику"
        manager -> ss "Блокує службові місця, оформлює групові замовлення"
        ss -> payGw "Проводить оплату й повернення коштів"
        ss -> notify "Надсилає квитки й сповіщення"
        ss -> maps "Показує розташування закладу"
        notify -> client "Доставляє квитки й сповіщення"

        // Рівень 2 - контейнери
        client -> web "Шукає події, бронює й оплачує місця" "HTTPS"
        admin -> web "Налаштовує зали й події, переглядає аналітику" "HTTPS"
        manager -> web "Блокує місця, оформлює групові замовлення" "HTTPS"
        web -> api "Викликає REST API з JWT, отримує статуси місць" "JSON/HTTPS, WSS"
        web -> payGw "Показує віджет оплати, отримує токен картки" "HTTPS"
        web -> maps "Показує карту з адресою закладу" "HTTPS, JavaScript SDK"
        api -> db "Читає й записує дані в транзакціях" "SQL/TCP"
        api -> payGw "Проводить платіж за токеном" "JSON/HTTPS"
        api -> redis "Ставить задачі, публікує й отримує статуси місць" "Redis" "Async"
        worker -> redis "Отримує задачі, публікує звільнені місця" "Redis" "Async"
        worker -> db "Звільняє прострочені утримання, записує показники" "SQL/TCP"
        worker -> notify "Надсилає квитки й сповіщення" "SMTP, Web Push"

        // Рівень 3 - компоненти API-сервера
        web -> authC "Надсилає запити з токеном JWT" "JSON/HTTPS"
        web -> wsC "Підписується на статуси місць події" "WSS"
        authC -> bookingV "Передає запит клієнта"
        authC -> paymentV "Передає запит клієнта"
        authC -> adminV "Передає запит адміністратора чи менеджера"
        authC -> repos "Читає облікові записи"
        bookingV -> bookingS "Передає вибір місць і бронювання"
        paymentV -> payS "Передає запит на оплату"
        adminV -> adminS "Передає команди налаштування"
        bookingS -> priceS "Запитує ціни обраних місць"
        bookingS -> repos "Блокує й зберігає місця, замовлення"
        bookingS -> evA "Публікує статуси місць" "" "Async"
        payS -> repos "Читає й зберігає замовлення, квитки"
        payS -> payA "Проводить платіж"
        payS -> evA "Ставить задачу надіслати квитки" "" "Async"
        priceS -> repos "Читає показники, зберігає ціни"
        adminS -> repos "Зберігає зали й події, читає продажі"
        repos -> db "Читає й записує дані" "SQL/TCP"
        payA -> payGw "Проводить платіж" "JSON/HTTPS"
        evA -> redis "Ставить задачі, публікує статуси" "Redis" "Async"
        wsC -> redis "Отримує статуси місць з каналу" "Redis" "Async"

        // Розгортання
        prod = deploymentEnvironment "Production" {
            deploymentNode "Пристрій користувача" "" "ПК або смартфон, сучасний браузер" {
                webInst = containerInstance web
            }
            deploymentNode "Хмарний хостинг" "" "VPS у дата-центрі провайдера" {
                deploymentNode "Сервер застосунків" "" "Ubuntu Server 24.04 LTS, Docker Engine" {
                    proxy = infrastructureNode "Зворотний проксі" "TLS 1.3, статичні файли SPA, маршрути /api і /ws" "nginx"
                    apiInst = containerInstance api
                    redisInst = containerInstance redis
                    workerInst = containerInstance worker
                }
                deploymentNode "Сервер бази даних" "" "Ubuntu Server 24.04 LTS, щоденне резервне копіювання" {
                    deploymentNode "СКБД" "" "MySQL 8.4 Community Server" {
                        dbInst = containerInstance db
                    }
                }
            }
        }
        webInst -> proxy "Завантажує SPA, надсилає запити, відкриває WebSocket" "HTTPS / WSS, порт 443"
        proxy -> apiInst "Передає запити й WebSocket-з’єднання" "HTTP / WS, порт 8000"
    }

    views {
        systemContext ss "Context" "Діаграма системного контексту" {
            include *
            autoLayout tb
        }

        container ss "Containers" "Діаграма контейнерів" {
            include *
            // зв'язок показано на діаграмі контексту
            exclude relationship==notify->client
            autoLayout tb
        }

        component api "Components" "Діаграма компонентів контейнера API-сервер" {
            include *
            // зв'язок показано на діаграмі контейнерів
            exclude relationship==web->payGw
            autoLayout tb
        }

        dynamic ss "UC06" "Динамічна діаграма UC-06 «Оплатити замовлення»" {
            client -> web "Вводить платіжні дані у віджеті оплати"
            web -> payGw "Отримує токен картки через віджет"
            web -> api "Надсилає запит на оплату замовлення з токеном"
            api -> db "Читає замовлення й перевіряє чинність утримання"
            api -> payGw "Проводить платіж на суму замовлення"
            api -> db "Позначає оплату, продає місця, зберігає квитки"
            api -> redis "Ставить задачу «надіслати квитки», публікує статуси"
            worker -> redis "Отримує задачу"
            worker -> notify "Надсилає квиток клієнту"
            notify -> client "Доставляє квиток"
            autoLayout lr
        }

        deployment ss prod "Deployment" "Діаграма розгортання, середовище Production" {
            include *
            // запити браузера проходять через зворотний проксі
            exclude relationship==webInst->apiInst
            autoLayout tb
        }

        styles {
            element "Element" {
                color #ffffff
            }
            element "Person" {
                shape Person
                background #08427b
            }
            element "Software System" {
                background #438dd5
            }
            element "External" {
                background #8b8b8b
            }
            element "Container" {
                background #438dd5
            }
            element "Browser" {
                shape WebBrowser
            }
            element "Database" {
                shape Cylinder
            }
            element "Queue" {
                shape Pipe
            }
            element "Component" {
                background #b7d6f4
                color #000000
            }
            element "Infrastructure Node" {
                background #e5e5e5
                color #000000
            }
            relationship "Relationship" {
                style dashed
            }
            relationship "Async" {
                style dotted
            }
        }
    }
}
