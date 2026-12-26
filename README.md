# Sistema Batch de Órdenes de Trabajo

Base de datos y procedimientos almacenados para gestionar las órdenes de trabajo (OT) de una empresa de internet, televisión y telefonía. Las solicitudes se registran en formato JSON y un proceso batch procesa las pendientes, dejando el resultado de cada una.

## Qué hace

- **Alta de cliente:** registra al cliente, sus direcciones, su oferta y genera la OT.
- **Cambio de producto:** cambia la oferta del cliente y actualiza sus servicios.
- **Asignación de agenda:** asigna técnico, fecha de visita y equipos disponibles.
- **Respuesta de OT:** actualiza el estado de la orden, los servicios y los equipos.
- **Proceso batch:** `procesarOTPendientes` recorre las solicitudes pendientes y llama al procedimiento que corresponde.

## Tecnologías y habilidades

- PostgreSQL y PL/pgSQL
- Modelo relacional de 40 tablas con claves primarias y foráneas
- Procedimientos almacenados y cursores
- Procesamiento de datos JSON
- Validaciones, manejo de excepciones y transacciones

## Instalación

Ejecutar en PostgreSQL, en este orden:

1. `Tablas Ordenes de trabajo.tab`
2. `Llaves primarias y foraneas.con`
3. `Datos de prueba para Sistema Batch.dat`
4. `Procedimientos.prc`
5. `GESTION_OT.sql` (proceso batch y ejemplo de prueba)

## Autor

Pablo Emanuel De Cristo Cavieres Körn