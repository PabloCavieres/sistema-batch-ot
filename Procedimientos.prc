CREATE OR REPLACE PROCEDURE procesarAltaCliente(
    pJson           JSON,
    OUT pExito      BOOLEAN,
    OUT pObservacion TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    vNombres        VARCHAR(190);
    vApePat         VARCHAR(190);
    vApeMat         VARCHAR(190);
    vCalleInst      VARCHAR(190);
    vComunaInst     VARCHAR(190);
    vObsInst        VARCHAR(4000);
    vCalleFact      VARCHAR(190);
    vComunaFact     VARCHAR(190);
    vObsFact        VARCHAR(4000);
    vCodigoOferta   INTEGER;  -- ahora es INTEGER
    vIdCliente      INTEGER;
    vIdDirInst      INTEGER;
    vIdDirFact      INTEGER;
    vIdOferta       INTEGER;
    vIdComunaInst   INTEGER;
    vIdComunaFact   INTEGER;
    vNumOt          INTEGER;
    vIdActivo       INTEGER;
    vIdDetalle      INTEGER;
    vContador       INTEGER;

    curServiciosOferta CURSOR FOR
        SELECT ID_SERVICIO, ID_OFERTA
        FROM SERVICIO_OFERTA
        WHERE ID_OFERTA = vIdOferta;

    vRowServ    SERVICIO_OFERTA%ROWTYPE;

BEGIN
    vNombres      := pJson->'datosCliente'->>'nombres';
    vApePat       := pJson->'datosCliente'->>'apellidoPaterno';
    vApeMat       := pJson->'datosCliente'->>'apellidoMaterno';
    vCalleInst    := pJson->'datosCliente'->'direccion-instalacion'->>'calle';
    vComunaInst   := pJson->'datosCliente'->'direccion-instalacion'->>'comuna';
    vObsInst      := pJson->'datosCliente'->'direccion-instalacion'->>'observacion';
    vCalleFact    := pJson->'datosCliente'->'direccion-facturacion'->>'calle';
    vComunaFact   := pJson->'datosCliente'->'direccion-facturacion'->>'comuna';
    vObsFact      := pJson->'datosCliente'->'direccion-facturacion'->>'observacion';
    vCodigoOferta := (pJson->'oferta'->>'codigo-oferta')::INTEGER;  -- cast a INTEGER

    IF vNombres IS NULL OR vApePat IS NULL THEN
        RAISE EXCEPTION 'Faltan datos obligatorios del cliente.';
    END IF;
    IF vCalleInst IS NULL OR vComunaInst IS NULL THEN
        RAISE EXCEPTION 'Faltan datos de la dirección de instalación.';
    END IF;
    IF vCodigoOferta IS NULL THEN
        RAISE EXCEPTION 'Falta el código de oferta.';
    END IF;

    -- VALIDAR OFERTA POR ID
    SELECT COUNT(*) INTO vContador FROM OFERTA
    WHERE ID_OFERTA = vCodigoOferta AND IND_VIGENCIA = TRUE;
    IF vContador = 0 THEN
        RAISE EXCEPTION 'La oferta % no existe o no está vigente.', vCodigoOferta;
    END IF;
    vIdOferta := vCodigoOferta;

    -- VALIDAR COMUNA INSTALACIÓN
    SELECT COUNT(*) INTO vContador FROM COMUNA WHERE NOM_COMUNA ILIKE vComunaInst;
    IF vContador = 0 THEN RAISE EXCEPTION 'La comuna de instalación % no existe.', vComunaInst; END IF;
    SELECT ID_COMUNA INTO vIdComunaInst FROM COMUNA WHERE NOM_COMUNA ILIKE vComunaInst;

    -- VALIDAR COMUNA FACTURACIÓN
    SELECT COUNT(*) INTO vContador FROM COMUNA WHERE NOM_COMUNA ILIKE vComunaFact;
    IF vContador = 0 THEN RAISE EXCEPTION 'La comuna de facturación % no existe.', vComunaFact; END IF;
    SELECT ID_COMUNA INTO vIdComunaFact FROM COMUNA WHERE NOM_COMUNA ILIKE vComunaFact;

    -- INSERTAR CLIENTE
    SELECT COALESCE(MAX(ID_CLIENTE), 0) + 1 INTO vIdCliente FROM CLIENTE;
    INSERT INTO CLIENTE (ID_CLIENTE, NOM_CLIENTE, APE_PAT_CLIENTE, APE_MAT_CLIENTE, RUT_CLIENTE, CORREO_CLIENTE)
    VALUES (vIdCliente, vNombres, vApePat, vApeMat, NULL, NULL);

    INSERT INTO SITUACION_CLIENTE (ID_CLIENTE, ID_ESTADO_CLIENTE, FEC_DESDE, FEC_HASTA)
    VALUES (vIdCliente, 1, NOW(), NULL);

    -- DIRECCIONES
    SELECT COALESCE(MAX(ID_DIRECCION), 0) + 1 INTO vIdDirInst FROM DIRECCION;
    INSERT INTO DIRECCION (ID_DIRECCION, CALLE, OBSERVACION, ID_COMUNA, TIP_DIRECCION, ID_CLIENTE)
    VALUES (vIdDirInst, vCalleInst, vObsInst, vIdComunaInst, 1, vIdCliente);

    SELECT COALESCE(MAX(ID_DIRECCION), 0) + 1 INTO vIdDirFact FROM DIRECCION;
    INSERT INTO DIRECCION (ID_DIRECCION, CALLE, OBSERVACION, ID_COMUNA, TIP_DIRECCION, ID_CLIENTE)
    VALUES (vIdDirFact, vCalleFact, vObsFact, vIdComunaFact, 2, vIdCliente);

    INSERT INTO OFERTA_CLIENTE (ID_CLIENTE, ID_OFERTA, FEC_DESDE, FEC_HASTA)
    VALUES (vIdCliente, vIdOferta, NOW(), NULL);

    -- OT
    SELECT COALESCE(MAX(NUM_OT), 1000) + 1 INTO vNumOt FROM ORDEN_TRABAJO;
    INSERT INTO ORDEN_TRABAJO (NUM_OT, FEC_INGRESO, NOM_CONTACTO, APE_PAT_CONTACTO, APE_MAT_CONTACTO, TIP_ORDEN, ID_CLIENTE, ID_DIRECCION)
    VALUES (vNumOt, NOW(), vNombres, vApePat, vApeMat, 1, vIdCliente, vIdDirInst);

    INSERT INTO ESTADO_ORDEN (NUM_OT, ID_ESTADO_OT, FEC_DESDE, FEC_HASTA)
    VALUES (vNumOt, 1, NOW(), NULL);

    -- ACTIVOS Y DETALLE
    FOR vRowServ IN curServiciosOferta LOOP
        SELECT COALESCE(MAX(ID_ACTIVO), 0) + 1 INTO vIdActivo FROM ACTIVO;
        INSERT INTO ACTIVO (ID_ACTIVO, FEC_ALTA_INSCRIPCION, FEC_ALTA_ACTIVACION, FEC_BAJA_INSCRIPCION, FEC_BAJA_DESACTIVACION, ID_ESTADO_ACTIVO, ID_CLIENTE, ID_SERVICIO, ID_EQUIPO, NUM_SERIE)
        VALUES (vIdActivo, NOW(), NULL, NULL, NULL, 1, vIdCliente, vRowServ.ID_SERVICIO, NULL, NULL);

        SELECT COALESCE(MAX(ID_DETALLE), 0) + 1 INTO vIdDetalle FROM DETALLE_ORDEN;
        INSERT INTO DETALLE_ORDEN (ID_DETALLE, NUM_OT, ID_SERVICIO, ID_EQUIPO, NUM_SERIE, ID_ACTIVO, ID_AGENDA, ID_ACCION_SOLICITUD, ID_ACCION_RESPUESTA, FEC_RESPUESTA)
        VALUES (vIdDetalle, vNumOt, vRowServ.ID_SERVICIO, NULL, NULL, vIdActivo, NULL, 1, NULL, NULL);
    END LOOP;

    pExito       := TRUE;
    pObservacion := 'Alta cliente ' || vNombres || ' ' || vApePat || ' procesada. OT: ' || vNumOt;

EXCEPTION WHEN OTHERS THEN
    pExito       := FALSE;
    pObservacion := SQLERRM;
END;
$$;


CREATE OR REPLACE PROCEDURE procesarCambioProducto(
    pJson           JSON,
    OUT pExito      BOOLEAN,
    OUT pObservacion TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    vCodigoCliente  VARCHAR(100);
    vCodigoOfNew    VARCHAR(100);
    vIdCliente      INTEGER;
    vIdOfertaOld    INTEGER;
    vIdOfertaNew    INTEGER;
    vNumOt          INTEGER;
    vIdActivo       INTEGER;
    vIdDireccion    INTEGER;
    vIdDetalle      INTEGER;
    vContador       INTEGER;
    vNomCliente     VARCHAR(190);
    vApePatCli      VARCHAR(190);
    vApeMatCli      VARCHAR(190);

    vRowOferta      OFERTA_CLIENTE%ROWTYPE;
    vRowActivo      ACTIVO%ROWTYPE;
    vRowServicio    SERVICIO_OFERTA%ROWTYPE;

    curOfertaActiva CURSOR FOR
        SELECT ID_CLIENTE, ID_OFERTA, FEC_DESDE, FEC_HASTA
        FROM OFERTA_CLIENTE
        WHERE ID_CLIENTE = vIdCliente AND FEC_HASTA IS NULL
        ORDER BY FEC_DESDE DESC LIMIT 1;

    curActivosBaja CURSOR FOR
        SELECT ID_ACTIVO, FEC_ALTA_INSCRIPCION, FEC_ALTA_ACTIVACION,
               FEC_BAJA_INSCRIPCION, FEC_BAJA_DESACTIVACION,
               ID_ESTADO_ACTIVO, ID_CLIENTE, ID_SERVICIO, ID_EQUIPO, NUM_SERIE
        FROM ACTIVO
        WHERE ID_CLIENTE = vIdCliente
          AND ID_ESTADO_ACTIVO NOT IN (4, 6)
          AND ID_SERVICIO NOT IN (
              SELECT ID_SERVICIO FROM SERVICIO_OFERTA WHERE ID_OFERTA = vIdOfertaNew
          );

    curServiciosNuevos CURSOR FOR
        SELECT ID_SERVICIO, ID_OFERTA
        FROM SERVICIO_OFERTA
        WHERE ID_OFERTA = vIdOfertaNew
          AND ID_SERVICIO NOT IN (
              SELECT ID_SERVICIO FROM SERVICIO_OFERTA WHERE ID_OFERTA = vIdOfertaOld
          );

BEGIN
    vCodigoCliente := pJson->>'codigo-cliente';
    vCodigoOfNew   := pJson->'oferta'->>'codigo-nueva-oferta';

    IF vCodigoCliente IS NULL THEN RAISE EXCEPTION 'Falta el código de cliente.'; END IF;
    IF vCodigoOfNew IS NULL THEN RAISE EXCEPTION 'Falta el código de nueva oferta.'; END IF;

    SELECT COUNT(*) INTO vContador FROM CLIENTE WHERE RUT_CLIENTE = vCodigoCliente;
    IF vContador = 0 THEN RAISE EXCEPTION 'El cliente con RUT % no existe.', vCodigoCliente; END IF;

    SELECT ID_CLIENTE, NOM_CLIENTE, APE_PAT_CLIENTE, APE_MAT_CLIENTE
    INTO vIdCliente, vNomCliente, vApePatCli, vApeMatCli
    FROM CLIENTE WHERE RUT_CLIENTE = vCodigoCliente;

    SELECT COUNT(*) INTO vContador FROM OFERTA WHERE NOM_OFERTA = vCodigoOfNew AND IND_VIGENCIA = TRUE;
    IF vContador = 0 THEN RAISE EXCEPTION 'La oferta % no existe o no está vigente.', vCodigoOfNew; END IF;
    SELECT ID_OFERTA INTO vIdOfertaNew FROM OFERTA WHERE NOM_OFERTA = vCodigoOfNew AND IND_VIGENCIA = TRUE;

    FOR vRowOferta IN curOfertaActiva LOOP
        vIdOfertaOld := vRowOferta.ID_OFERTA;
    END LOOP;
    IF vIdOfertaOld IS NULL THEN RAISE EXCEPTION 'El cliente % no tiene oferta activa.', vIdCliente; END IF;
    IF vIdOfertaOld = vIdOfertaNew THEN RAISE EXCEPTION 'El cliente % ya tiene esa oferta activa.', vIdCliente; END IF;

    SELECT ID_DIRECCION INTO vIdDireccion FROM DIRECCION WHERE ID_CLIENTE = vIdCliente ORDER BY ID_DIRECCION ASC LIMIT 1;

    UPDATE OFERTA_CLIENTE SET FEC_HASTA = NOW()
    WHERE ID_CLIENTE = vIdCliente AND ID_OFERTA = vIdOfertaOld AND FEC_HASTA IS NULL;

    INSERT INTO OFERTA_CLIENTE (ID_CLIENTE, ID_OFERTA, FEC_DESDE, FEC_HASTA)
    VALUES (vIdCliente, vIdOfertaNew, NOW(), NULL);

    FOR vRowActivo IN curActivosBaja LOOP
        UPDATE ACTIVO SET ID_ESTADO_ACTIVO = 6, FEC_BAJA_INSCRIPCION = NOW()
        WHERE ID_ACTIVO = vRowActivo.ID_ACTIVO;
    END LOOP;

    SELECT COALESCE(MAX(NUM_OT), 1000) + 1 INTO vNumOt FROM ORDEN_TRABAJO;
    INSERT INTO ORDEN_TRABAJO (NUM_OT, FEC_INGRESO, NOM_CONTACTO, APE_PAT_CONTACTO, APE_MAT_CONTACTO, TIP_ORDEN, ID_CLIENTE, ID_DIRECCION)
    VALUES (vNumOt, NOW(), vNomCliente, vApePatCli, vApeMatCli, 2, vIdCliente, vIdDireccion);

    INSERT INTO ESTADO_ORDEN (NUM_OT, ID_ESTADO_OT, FEC_DESDE, FEC_HASTA)
    VALUES (vNumOt, 1, NOW(), NULL);

    FOR vRowServicio IN curServiciosNuevos LOOP
        SELECT COALESCE(MAX(ID_ACTIVO), 0) + 1 INTO vIdActivo FROM ACTIVO;
        INSERT INTO ACTIVO (ID_ACTIVO, FEC_ALTA_INSCRIPCION, FEC_ALTA_ACTIVACION, FEC_BAJA_INSCRIPCION, FEC_BAJA_DESACTIVACION, ID_ESTADO_ACTIVO, ID_CLIENTE, ID_SERVICIO, ID_EQUIPO, NUM_SERIE)
        VALUES (vIdActivo, NOW(), NULL, NULL, NULL, 1, vIdCliente, vRowServicio.ID_SERVICIO, NULL, NULL);

        SELECT COALESCE(MAX(ID_DETALLE), 0) + 1 INTO vIdDetalle FROM DETALLE_ORDEN;
        INSERT INTO DETALLE_ORDEN (ID_DETALLE, NUM_OT, ID_SERVICIO, ID_EQUIPO, NUM_SERIE, ID_ACTIVO, ID_AGENDA, ID_ACCION_SOLICITUD, ID_ACCION_RESPUESTA, FEC_RESPUESTA)
        VALUES (vIdDetalle, vNumOt, vRowServicio.ID_SERVICIO, NULL, NULL, vIdActivo, NULL, 3, NULL, NULL);
    END LOOP;

    UPDATE SITUACION_CLIENTE SET FEC_HASTA = NOW() WHERE ID_CLIENTE = vIdCliente AND FEC_HASTA IS NULL;
    INSERT INTO SITUACION_CLIENTE (ID_CLIENTE, ID_ESTADO_CLIENTE, FEC_DESDE, FEC_HASTA)
    VALUES (vIdCliente, 7, NOW(), NULL);

    pExito       := TRUE;
    pObservacion := 'Cambio de oferta cliente ' || vIdCliente || ' procesado. OT: ' || vNumOt;

EXCEPTION WHEN OTHERS THEN
    pExito       := FALSE;
    pObservacion := SQLERRM;
END;
$$;


CREATE OR REPLACE PROCEDURE procesarAsignacionAgenda(
    pJson           JSON,
    OUT pExito      BOOLEAN,
    OUT pObservacion TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    vNumOt              INTEGER;
    vIdTecnicoInp       INTEGER;
    vTecnicoAsignado    INTEGER;
    vNuevoIdAgenda      INTEGER;
    vFechaUltVisita     DATE;
    vFechaProxVisita    DATE;
    vIdComunaOt         INTEGER;
    vSerieAsignada      INTEGER;
    vContador           INTEGER;
    vRegDetalle         DETALLE_ORDEN%ROWTYPE;
    vRowTec             TECNICO_EMPRESA%ROWTYPE;

    equiposPendientes CURSOR FOR
        SELECT ID_DETALLE, NUM_OT, ID_SERVICIO, ID_EQUIPO,
               NUM_SERIE, ID_ACTIVO, ID_AGENDA,
               ID_ACCION_SOLICITUD, ID_ACCION_RESPUESTA, FEC_RESPUESTA
        FROM DETALLE_ORDEN
        WHERE NUM_OT = vNumOt AND NUM_SERIE IS NULL AND ID_EQUIPO IS NOT NULL;

    curTecnico CURSOR FOR
        SELECT TE.ID_TECNICO, TE.ID_EMPRESA, TE.FEC_DESDE, TE.FEC_HASTA
        FROM COMUNA_ZONA CZ
        JOIN ZONA_EMPRESA ZE ON ZE.ID_ZONA = CZ.ID_ZONA
        JOIN TECNICO_EMPRESA TE ON TE.ID_EMPRESA = ZE.ID_EMPRESA
        WHERE CZ.ID_COMUNA = vIdComunaOt
          AND CZ.FEC_HASTA IS NULL AND ZE.FEC_HASTA IS NULL AND TE.FEC_HASTA IS NULL
        LIMIT 1;

BEGIN
    vNumOt        := (pJson->>'numero-OT')::INTEGER;
    vIdTecnicoInp := (pJson->>'id-tecnico')::INTEGER;

    SELECT COUNT(*) INTO vContador FROM ORDEN_TRABAJO WHERE NUM_OT = vNumOt;
    IF vContador = 0 THEN RAISE EXCEPTION 'La OT [%] no existe.', vNumOt; END IF;

    IF vIdTecnicoInp IS NULL THEN
        SELECT D.ID_COMUNA INTO vIdComunaOt
        FROM DIRECCION D JOIN ORDEN_TRABAJO OT ON OT.ID_DIRECCION = D.ID_DIRECCION
        WHERE OT.NUM_OT = vNumOt;

        FOR vRowTec IN curTecnico LOOP
            vTecnicoAsignado := vRowTec.ID_TECNICO;
        END LOOP;

        IF vTecnicoAsignado IS NULL THEN
            RAISE EXCEPTION 'No existe técnico para la comuna [%] de la OT [%].', vIdComunaOt, vNumOt;
        END IF;
    ELSE
        SELECT COUNT(*) INTO vContador FROM TECNICO WHERE ID_TECNICO = vIdTecnicoInp;
        IF vContador = 0 THEN RAISE EXCEPTION 'El técnico [%] no existe.', vIdTecnicoInp; END IF;
        vTecnicoAsignado := vIdTecnicoInp;
    END IF;

    SELECT MAX(FEC_VISITA) INTO vFechaUltVisita FROM AGENDA WHERE ID_TECNICO = vTecnicoAsignado;
    vFechaProxVisita := COALESCE(vFechaUltVisita, CURRENT_DATE) + 1;

    SELECT COALESCE(MAX(ID_AGENDA), 0) + 1 INTO vNuevoIdAgenda FROM AGENDA;
    INSERT INTO AGENDA (ID_AGENDA, FEC_VISITA, HORA_INICIO, HORA_TERMINO, ID_TECNICO, NUM_OT)
    VALUES (vNuevoIdAgenda, vFechaProxVisita, '09:00', '11:00', vTecnicoAsignado, vNumOt);

    INSERT INTO ESTADO_AGENDA (ID_AGENDA, ID_ESTADO_VISITA, FEC_DESDE, OBSERVACION)
    VALUES (vNuevoIdAgenda, 1, CURRENT_TIMESTAMP, 'Agenda asignada por sistema batch');

    UPDATE DETALLE_ORDEN SET ID_AGENDA = vNuevoIdAgenda WHERE NUM_OT = vNumOt;

    UPDATE ESTADO_ORDEN SET FEC_HASTA = CURRENT_TIMESTAMP WHERE NUM_OT = vNumOt AND FEC_HASTA IS NULL;
    INSERT INTO ESTADO_ORDEN (NUM_OT, ID_ESTADO_OT, FEC_DESDE, FEC_HASTA)
    VALUES (vNumOt, 2, CURRENT_TIMESTAMP, NULL);

    FOR vRegDetalle IN equiposPendientes LOOP
        SELECT A.NUM_SERIE INTO vSerieAsignada
        FROM ARTICULO A JOIN DISPONIBILIDAD_ARTICULO DA ON DA.NUM_SERIE = A.NUM_SERIE
        WHERE A.ID_EQUIPO = vRegDetalle.ID_EQUIPO AND DA.ID_ESTADO_ARTICULO = 1 AND DA.FEC_HASTA IS NULL
        LIMIT 1;

        IF vSerieAsignada IS NOT NULL THEN
            UPDATE DETALLE_ORDEN SET NUM_SERIE = vSerieAsignada WHERE ID_DETALLE = vRegDetalle.ID_DETALLE;
            UPDATE DISPONIBILIDAD_ARTICULO SET FEC_HASTA = CURRENT_TIMESTAMP WHERE NUM_SERIE = vSerieAsignada AND FEC_HASTA IS NULL;
            INSERT INTO DISPONIBILIDAD_ARTICULO (NUM_SERIE, ID_ESTADO_ARTICULO, FEC_DESDE, FEC_HASTA)
            VALUES (vSerieAsignada, 2, CURRENT_TIMESTAMP, NULL);
        ELSE
            RAISE EXCEPTION 'Sin stock para equipo [%] en OT [%].', vRegDetalle.ID_EQUIPO, vNumOt;
        END IF;
    END LOOP;

    pExito       := TRUE;
    pObservacion := 'Agenda asignada OT ' || vNumOt || ', técnico ' || vTecnicoAsignado || ', fecha ' || vFechaProxVisita;

EXCEPTION WHEN OTHERS THEN
    pExito       := FALSE;
    pObservacion := SQLERRM;
END;
$$;


CREATE OR REPLACE PROCEDURE procesarRespuestaOT(
    pJson           JSON,
    OUT pExito      BOOLEAN,
    OUT pObservacion TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    vNumOt          INTEGER;
    vEstadoTxt      VARCHAR(100);
    vIdEstado       INTEGER;
    vEstDet         VARCHAR(50);
    vContador       INTEGER;
    vIdClienteOt    INTEGER;
    vRowDetalle     DETALLE_ORDEN%ROWTYPE;

    curDetalle CURSOR FOR
        SELECT ID_DETALLE, NUM_OT, ID_SERVICIO, ID_EQUIPO,
               NUM_SERIE, ID_ACTIVO, ID_AGENDA,
               ID_ACCION_SOLICITUD, ID_ACCION_RESPUESTA, FEC_RESPUESTA
        FROM DETALLE_ORDEN
        WHERE NUM_OT = vNumOt AND ID_ACTIVO IS NOT NULL;

BEGIN
    vNumOt     := (pJson->>'numero-ot')::INTEGER;
    vEstadoTxt :=  pJson->>'estado-ot';

    SELECT COUNT(*) INTO vContador FROM ORDEN_TRABAJO WHERE NUM_OT = vNumOt;
    IF vContador = 0 THEN RAISE EXCEPTION 'La OT [%] no existe.', vNumOt; END IF;

    vIdEstado := CASE
        WHEN vEstadoTxt ILIKE 'En proceso' THEN 4
        WHEN vEstadoTxt ILIKE 'Finalizada' THEN 9
        WHEN vEstadoTxt ILIKE 'Cancelada'  THEN 6
        ELSE 3
    END;

    UPDATE ESTADO_ORDEN SET FEC_HASTA = CURRENT_TIMESTAMP WHERE NUM_OT = vNumOt AND FEC_HASTA IS NULL;
    INSERT INTO ESTADO_ORDEN (NUM_OT, ID_ESTADO_OT, FEC_DESDE, FEC_HASTA)
    VALUES (vNumOt, vIdEstado, CURRENT_TIMESTAMP, NULL);

    FOR vRowDetalle IN curDetalle LOOP
        SELECT TRIM(LOWER(elem->>'estado')) INTO vEstDet
        FROM json_array_elements(pJson->'detalle') AS elem
        WHERE (elem->>'id-detalle')::INTEGER = vRowDetalle.ID_DETALLE;

        IF vEstDet IS NULL THEN CONTINUE; END IF;

        IF vEstDet = 'aprobado' THEN
            UPDATE DETALLE_ORDEN SET FEC_RESPUESTA = CURRENT_TIMESTAMP, ID_ACCION_RESPUESTA = 1
            WHERE ID_DETALLE = vRowDetalle.ID_DETALLE AND NUM_OT = vNumOt;

            UPDATE ACTIVO SET ID_ESTADO_ACTIVO = 2, FEC_ALTA_ACTIVACION = CURRENT_TIMESTAMP
            WHERE ID_ACTIVO = vRowDetalle.ID_ACTIVO;

            IF vRowDetalle.NUM_SERIE IS NOT NULL THEN
                UPDATE DISPONIBILIDAD_ARTICULO SET FEC_HASTA = CURRENT_TIMESTAMP WHERE NUM_SERIE = vRowDetalle.NUM_SERIE AND FEC_HASTA IS NULL;
                INSERT INTO DISPONIBILIDAD_ARTICULO (NUM_SERIE, ID_ESTADO_ARTICULO, FEC_DESDE, FEC_HASTA)
                VALUES (vRowDetalle.NUM_SERIE, 3, CURRENT_TIMESTAMP, NULL);
            END IF;

        ELSIF vEstDet = 'cancelado' THEN
            UPDATE DETALLE_ORDEN SET FEC_RESPUESTA = CURRENT_TIMESTAMP, ID_ACCION_RESPUESTA = 8
            WHERE ID_DETALLE = vRowDetalle.ID_DETALLE AND NUM_OT = vNumOt;

            UPDATE ACTIVO SET ID_ESTADO_ACTIVO = 28, FEC_BAJA_INSCRIPCION = CURRENT_TIMESTAMP
            WHERE ID_ACTIVO = vRowDetalle.ID_ACTIVO;

            IF vRowDetalle.NUM_SERIE IS NOT NULL THEN
                UPDATE DISPONIBILIDAD_ARTICULO SET FEC_HASTA = CURRENT_TIMESTAMP WHERE NUM_SERIE = vRowDetalle.NUM_SERIE AND FEC_HASTA IS NULL;
                INSERT INTO DISPONIBILIDAD_ARTICULO (NUM_SERIE, ID_ESTADO_ARTICULO, FEC_DESDE, FEC_HASTA)
                VALUES (vRowDetalle.NUM_SERIE, 1, CURRENT_TIMESTAMP, NULL);
            END IF;
        END IF;
    END LOOP;

    IF vIdEstado = 9 THEN
        SELECT ID_CLIENTE INTO vIdClienteOt FROM ORDEN_TRABAJO WHERE NUM_OT = vNumOt;
        UPDATE SITUACION_CLIENTE SET FEC_HASTA = CURRENT_TIMESTAMP WHERE ID_CLIENTE = vIdClienteOt AND FEC_HASTA IS NULL;
        INSERT INTO SITUACION_CLIENTE (ID_CLIENTE, ID_ESTADO_CLIENTE, FEC_DESDE, FEC_HASTA)
        VALUES (vIdClienteOt, 2, CURRENT_TIMESTAMP, NULL);
    END IF;

    pExito       := TRUE;
    pObservacion := 'Respuesta OT ' || vNumOt || ' procesada. Estado: ' || vEstadoTxt;

EXCEPTION WHEN OTHERS THEN
    pExito       := FALSE;
    pObservacion := SQLERRM;
END;
$$;