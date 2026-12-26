--Prueba Sistema batch
CREATE OR REPLACE PROCEDURE procesarOTPendientes()
LANGUAGE plpgsql
AS $$
DECLARE

estadoTransac INTEGER;
descObservacion TEXT;
ejecucionProceso BOOLEAN;
fechaInicioTransac TIMESTAMP;
fechaFinTransac TIMESTAMP;

otPendientes CURSOR FOR
SELECT id_transaccion, dato_transac,dato_transac->>'accion' accion_transac
FROM gestion_ot
WHERE id_estado = 0 ;

BEGIN
    FOR reg IN otPendientes LOOP
		fechaInicioTransac := NOW();

		IF reg.accion_transac = 'alta-cliente' THEN
			CALL procesarAltaCliente(reg.dato_transac, ejecucionProceso, descObservacion);
		ELSIF reg.accion_transac = 'cambio-producto' THEN
			CALL procesarCambioProducto(reg.dato_transac, ejecucionProceso, descObservacion);
		ELSIF reg.accion_transac = 'asignacion-agenda' THEN
			CALL procesarAsignacionAgenda(reg.dato_transac, ejecucionProceso, descObservacion);
		ELSIF reg.accion_transac = 'respuesta' THEN
			CALL procesarRespuestaOT(reg.dato_transac, ejecucionProceso, descObservacion);
		END IF;
			
		IF ejecucionProceso THEN
			estadoTransac := 1;
		ELSE
			estadoTransac := 2;
		END IF;

		fechaFinTransac := NOW();
		
		UPDATE gestion_ot 
		SET id_estado = estadoTransac,
			desc_transac = descObservacion,
			fec_ini_proceso = fechaInicioTransac,
			fec_fin_proceso = fechaFinTransac
		WHERE id_transaccion = reg.id_transaccion;
		COMMIT;
	END LOOP;
END;
$$;

--ejemplo de un insert
insert into gestion_ot (id_transaccion, id_estado, fec_ingreso, dato_transac) values
(51, 0,now(),
'{
	"accion":"alta-cliente",
	"datosCliente":{
			"nombres":"Jessica Antonia",
			"apellidoPaterno":"Faundez",
			"apellidoMaterno":"Carceres",
			"direccion-instalacion":{
						"calle":"Los Alerces # 234",
						"comuna":"Maipú",
						"observacion":"al frente del domicilio hay una plaza"
								},
			"direccion-facturacion":{
						"calle":"Los Alerces # 234",
						"comuna":"Maipú",
						"observacion":"al frente del domicilio hay una plaza"
								}
		},
	"oferta":{
		"codigo-oferta":"34",
		"servicios-opcionales":["331","345"],
		"equipos-opcionales":["567","78765"]
	}
}'
);

--revisión de datos
select dato_transac->>'accion' from gestion_ot;


SELECT id_transaccion, dato_transac,dato_transac->>'accion' accion_transac
FROM gestion_ot
WHERE id_estado = 0 ;

CALL procesarOTPendientes();

SELECT id_transaccion, id_estado, desc_transac, fec_ini_proceso, fec_fin_proceso
FROM gestion_ot;


