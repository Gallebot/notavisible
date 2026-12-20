# NotaVisible

App de iOS para tener una nota corta siempre a la vista: la fijas y queda como Actividad en Vivo en la pantalla bloqueada y en la Isla Dinámica, sin abrir la app.

SwiftUI · ActivityKit · WidgetKit · App Intents · EventKit · UserNotifications · iOS 18+

## Qué hace

Guarda notas de hasta 160 caracteres, con foto opcional. Una de ellas se puede fijar "en vivo" con el color que quieras; tocarla abre la nota y desde la misma actividad se puede cerrar. También importa pendientes de Recordatorios (y los mantiene sincronizados al completarlos) y manda avisos locales, de una vez o repetidos.

## Cómo está armada

- `reReminder/`: la app (pantallas, `NoteStore` con Observation, servicios de actividad, recordatorios y avisos).
- `reReminderWidgets/`: la extensión que dibuja la actividad en la pantalla bloqueada, la Isla Dinámica y el Apple Watch.
- `Shared/`: modelos y almacenamiento compartido entre ambos targets.

App y extensión comparten un App Group. Las notas se guardan en un JSON con escritura atómica y las fotos como archivos aparte. La actividad recibe solo el id, el texto y el color de la nota; para abrirla usa un deep link `rereminder://nota/<id>` y para cerrarla un App Intent. No usa servidor ni dependencias externas.

## Abrirla

Abre `reReminder.xcodeproj` (Xcode 16+). Para correrla en un iPhone, elige tu equipo en *Signing & Capabilities* para los dos targets y cambia el App Group (`group.com.gallebot.rereminder`) por uno tuyo. Ese valor también está en `Shared/SharedStorage.swift`.

La CI compila para el simulador sin firmar.

MIT
