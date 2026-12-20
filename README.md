# NotaVisible

NotaVisible es una app de iOS para tener una nota breve a la vista sin abrir la app. El modo **En vivo** fija la nota como una Actividad en Vivo que se muestra en la pantalla bloqueada y en la Isla Dinámica de los iPhone compatibles. La extensión de WidgetKit también adapta la tarjeta para el grupo inteligente de un Apple Watch vinculado.

## Funciones

- Crea, edita y busca notas de hasta 160 caracteres. Puedes adjuntar una foto, marcar notas como completadas y reabrirlas.
- Fija una nota en **En vivo** y personaliza el color de la tarjeta. La vista compacta de la Isla Dinámica muestra un pin y la vista expandida muestra el texto. Puedes tocar la tarjeta para abrir la nota o cerrarla desde los controles de la actividad.
- Importa pendientes de Apple Recordatorios o guarda allí una nota, con fecha y hora opcionales. Las notas vinculadas reflejan los cambios de estado de completado en ambas apps.
- Envía una notificación local inmediata con **Único** o programa avisos repetidos con **Infinito**. Ambos modos admiten una foto adjunta.

La extensión registra únicamente la Actividad en Vivo en WidgetKit. iOS determina cuándo mostrarla y limita su duración a ocho horas de actividad, con hasta cuatro horas adicionales en la pantalla bloqueada. [Documentación de ActivityKit](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)

## Capturas

[Lista de capturas pendientes y pasos para tomarlas](docs/screenshots/README.md).

## Arquitectura

```mermaid
flowchart LR
    App["App iOS · reReminder"]
    Widgets["Extensión WidgetKit · reReminderWidgets"]
    Group["App Group · JSON y fotos"]
    Activity["ActivityKit · estado de la Actividad en Vivo"]
    Events["EventKit · Apple Recordatorios"]
    Notifications["UserNotifications · avisos locales"]

    App -->|Guarda y lee notas| Group
    Widgets -.->|Comparte el acceso al contenedor| Group
    App -->|Inicia, actualiza y termina| Activity
    Activity -->|Entrega el estado para renderizar| Widgets
    Widgets -->|Abre la nota por enlace| App
    App <-->|Importa y actualiza notas vinculadas| Events
    App -->|Programa avisos| Notifications
```

| Ruta | Responsabilidad |
| --- | --- |
| [`reReminder/`](reReminder/) | Pantallas SwiftUI, estado de las notas e integración con ActivityKit, EventKit y UserNotifications. |
| [`reReminderWidgets/`](reReminderWidgets/) | Presentaciones de la Actividad en Vivo para pantalla bloqueada, Isla Dinámica y Apple Watch. |
| [`Shared/`](Shared/) | Modelos, vistas compartidas, persistencia, enlaces internos e intent para cerrar la actividad. |
| [`Config/`](Config/) | Archivos Info.plist y permisos de App Groups para ambos targets. |

### Stack y decisiones técnicas

- **Swift, SwiftUI y Observation.** `NoteStore` concentra el estado observable de las notas. Los servicios gestionan por separado las actividades, los recordatorios y los avisos.
- **Foundation y App Groups.** El estado se guarda localmente en `notas.json` con escritura atómica, y las fotos se guardan como JPEG en archivos aparte. Si el contenedor compartido no está disponible, la app usa Application Support.
- **ActivityKit, WidgetKit y App Intents.** Una sola actividad local sigue a la nota seleccionada. La app envía su identificador, texto y color mediante `ContentState`. La extensión dibuja la tarjeta con ese estado y usa un intent para cerrarla y un enlace `rereminder://nota/<uuid>` para abrir la nota.
- **EventKit, UserNotifications y PhotosUI.** La app usa el permiso de Recordatorios para vincular notas, delega los avisos al sistema y toma las fotos adjuntas del selector de iOS. No requiere servidor propio ni dependencias externas.

## Requisitos

- Mac con **Xcode 16 o posterior** y SDK de **iOS 18 o posterior**. El destino mínimo es iOS 18 por la presentación de la actividad para Apple Watch. [Notas de Xcode 16](https://developer.apple.com/documentation/xcode-release-notes/xcode-16-release-notes), [familias de Actividades en Vivo](https://developer.apple.com/documentation/widgetkit/activityfamily)
- Simulador de iOS o un iPhone con iOS 18 o posterior. Para probar la Isla Dinámica usa un iPhone compatible. Para comprobar el grupo inteligente usa un Apple Watch vinculado compatible con watchOS 11 o posterior. [Live Activities en Apple Watch](https://developer.apple.com/videos/play/wwdc2024/10068/)

## Abrir y firmar

1. Abre `reReminder.xcodeproj` en Xcode y selecciona el esquema compartido **reReminder**. La app incorpora la extensión **reReminderWidgets**.
2. Para ejecutar en un iPhone, activa **Automatically manage signing** en **Signing & Capabilities** para ambos targets. Selecciona el mismo **Team** de Apple Developer con acceso a App Groups y asigna identificadores de bundle propios. Usa el identificador de la app como prefijo del de la extensión, por ejemplo `com.tudominio.notavisible` y `com.tudominio.notavisible.widgets`.
3. En **Signing & Capabilities → App Groups**, registra o elige un grupo de tu equipo, por ejemplo `group.com.tudominio.notavisible`, y selecciona ese mismo grupo en ambos targets. Comprueba que figure en los archivos [`reReminder.entitlements`](Config/reReminder.entitlements) y [`reReminderWidgets.entitlements`](Config/reReminderWidgets.entitlements). Actualiza `appGroupID` en [`SharedStorage.swift`](Shared/SharedStorage.swift) con el mismo valor. [Configuración de App Groups en Xcode](https://developer.apple.com/documentation/xcode/configuring-app-groups)
4. Selecciona el iPhone y ejecuta con **Run**. Concede acceso a Recordatorios y a notificaciones al usar cada función. Activa las Actividades en Vivo en Ajustes si están deshabilitadas.

Para compilar para el simulador sin configurar la firma, ejecuta desde la raíz el mismo comando que usa [GitHub Actions](.github/workflows/ci.yml).

```sh
xcodebuild -project reReminder.xcodeproj -scheme reReminder \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

## Licencia

[MIT](LICENSE).

## English summary

NotaVisible is a native SwiftUI app that keeps a short note visible as a Live Activity on the Lock Screen and Dynamic Island. Its WidgetKit extension also provides a layout for the Apple Watch Smart Stack. You can import tasks from Apple Reminders, attach photos to notes and send immediate or repeating local notifications. Open `reReminder.xcodeproj` in Xcode 16 or later. The app targets iOS 18 and later.
