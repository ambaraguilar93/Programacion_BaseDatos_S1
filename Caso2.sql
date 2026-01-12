-- Testing Caso 2

/*
Explicacion del Caso:
Clientes que tienen creditos con el banco pueden flexibizar el pago de las cuotas
El banco ofrece diferentes tasas 
Opciones de creditos: hipotecario, consumo, automotriz
---
Procesar en un bloque PL/SQL anonimo a los clientes de forma individual
Modificar la tabla CUOTA_CREDITO_CLIENTE
Las nuevas cuotas deben ser generadas automaticamente por el bloque
- Numero de cuotas correlativos a partir de la ultima cuota procesada
- Fecha Vencimiento considera mes siguiente a la fecha de la ultima cuota procesada
- Monto cuota sera el valor segun tasa
- Monto pagado, fecha pago, saldo por pagar y forma pago NULL
Si el cliente solicito mas de un credito, la ultima cuota procesada debe quedar
como pagada.
Ejecutar el bloque para cada uno de los clientes, la tabla debera mostrar los datos.
*/

-- Habilita la salida por consola
SET SERVEROUTPUT ON;

/*Declaración de variables BIND
  Valores que se ingreseran de forma parametrica al bloque */
VARIABLE b_nro_cliente NUMBER
VARIABLE b_nro_solic_credito NUMBER
VARIABLE b_cant_cuotas NUMBER

/*Asignacion de valores a las variables BIND antes de ejecutar el bloque.*/
/*Al ejecutar el bloque PL/SQL se debe hacer individualmente, ya que ejecutar 
todos los clientes sobreescribe la informacion, por eso es que estan comentados*/

--Cliente de prueba 1
--EXEC :b_nro_cliente := 5;
--EXEC :b_nro_solic_credito := 2001;
--EXEC :b_cant_cuotas := 2;

--Cliente de prueba 2
--EXEC :b_nro_cliente := 67;
--EXEC :b_nro_solic_credito := 3004;
--EXEC :b_cant_cuotas := 1;

--Cliente de prueba 3
--EXEC :b_nro_cliente := 13;
--EXEC :b_nro_solic_credito := 2004;
--EXEC :b_cant_cuotas := 1;

DECLARE
/*Toma los valores de las variables BIND a variables locales PL/SQL, 
lo que permite su uso dentro del bloque.*/
    v_nro_cliente       NUMBER := :b_nro_cliente;
    v_nro_solic_credito NUMBER := :b_nro_solic_credito;
    v_cant_cuotas       NUMBER := :b_cant_cuotas;
-- Variables de credito
    v_nombre_credito CREDITO.nombre_credito%TYPE;
    v_fecha_solic   CREDITO_CLIENTE.fecha_solic_cred%TYPE;
-- Variables de cuotas
    v_ult_nro_cuota     CUOTA_CREDITO_CLIENTE.nro_cuota%TYPE;
    v_ult_fecha_venc    CUOTA_CREDITO_CLIENTE.fecha_venc_cuota%TYPE;
    v_ult_valor_cuota   CUOTA_CREDITO_CLIENTE.valor_cuota%TYPE;
-- Variables de tasa de interes y nueva cuota
    v_tasa_interes      NUMBER := 0;
    v_valor_nueva_cuota NUMBER;
-- Variable de anio actual y contador de creditos
    v_anio_actual       NUMBER := EXTRACT(YEAR FROM SYSDATE);
    v_cont_creditos_ant NUMBER;

BEGIN
/*Mensajes informativos para visualizar informacion*/
    DBMS_OUTPUT.PUT_LINE('=== INICIO PROCESO POSTERGACION ===');
    DBMS_OUTPUT.PUT_LINE('Cliente: ' || v_nro_cliente);
    DBMS_OUTPUT.PUT_LINE('Crédito : ' || v_nro_solic_credito);
    DBMS_OUTPUT.PUT_LINE('Cuotas a postergar: ' || v_cant_cuotas);
    /*---------------------------------------------*/
    DBMS_OUTPUT.PUT_LINE('Obteniendo datos del crédito...');

/*Consulta SQL que obtiene el tipo de credito y fecha de solicitud
para determinar la tasa de interes que se aplicara*/
    SELECT c.nombre_credito,
           cc.fecha_solic_cred
    INTO v_nombre_credito,
         v_fecha_solic
    FROM CREDITO_CLIENTE cc
    JOIN CREDITO c ON cc.cod_credito = c.cod_credito
    WHERE cc.nro_solic_credito = v_nro_solic_credito
    AND cc.nro_cliente = v_nro_cliente;

    DBMS_OUTPUT.PUT_LINE('Tipo de crédito: ' || v_nombre_credito);
    /*---------------------------------------------*/
    DBMS_OUTPUT.PUT_LINE('Obteniendo última cuota del crédito...');

/*Consulta SQL que obtiene la ultima cuota procesada del credito para
generar nuevas cuotas correlativas y definir fecha y monto base*/
    SELECT nro_cuota, fecha_venc_cuota, valor_cuota
    INTO v_ult_nro_cuota, v_ult_fecha_venc, v_ult_valor_cuota
    FROM CUOTA_CREDITO_CLIENTE
    WHERE nro_solic_credito = v_nro_solic_credito
      AND nro_cuota = (
            SELECT MAX(nro_cuota)
            FROM CUOTA_CREDITO_CLIENTE
            WHERE nro_solic_credito = v_nro_solic_credito
      );

    DBMS_OUTPUT.PUT_LINE('Última cuota: ' || v_ult_nro_cuota);
    DBMS_OUTPUT.PUT_LINE('Fecha vencimiento última cuota: ' || TO_CHAR(v_ult_fecha_venc,'DD-MM-YYYY'));
    DBMS_OUTPUT.PUT_LINE('Valor última cuota: ' || v_ult_valor_cuota);

    /*---------------------------------------------*/
    DBMS_OUTPUT.PUT_LINE('Calculando tasa de interés...');

/*Evaluacion del tipo de credito para aplicar tasa correspondiente*/   
    IF v_nombre_credito = 'Cr�dito Hipotecario' THEN
        IF v_cant_cuotas = 1 THEN
            v_tasa_interes := 0;
        ELSE
        v_tasa_interes := 0.005;
        END IF;

    ELSIF v_nombre_credito = 'Cr�dito de Consumo' THEN
        v_tasa_interes := 0.01;

    ELSIF v_nombre_credito = 'Cr�dito Automotriz' THEN
        v_tasa_interes := 0.02;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Tasa aplicada: ' || (v_tasa_interes * 100) || '%');

    /*---------------------------------------------*/
    DBMS_OUTPUT.PUT_LINE('Verificando créditos del año anterior...');
    
/*Consulta SQL que obtiene la cantidad de creditos solicitados por el cliente
el anio anterior*/
    SELECT COUNT(*)
    INTO v_cont_creditos_ant
    FROM CREDITO_CLIENTE
    WHERE nro_cliente = v_nro_cliente
    AND EXTRACT(YEAR FROM fecha_solic_cred) = EXTRACT(YEAR FROM SYSDATE) - 1;

    DBMS_OUTPUT.PUT_LINE('Créditos año anterior: ' || v_cont_creditos_ant);

    IF v_cont_creditos_ant > 1 THEN
    DBMS_OUTPUT.PUT_LINE('Condonación aplicada: última cuota original pagada');

/*Se marca la ultima cuota como pagada y se ejecuta solo si el cliente tiene
mas de un credito el anio anterior*/
    UPDATE CUOTA_CREDITO_CLIENTE
    SET fecha_pago_cuota = v_ult_fecha_venc,
        monto_pagado     = v_ult_valor_cuota
    WHERE nro_solic_credito = v_nro_solic_credito
      AND nro_cuota = v_ult_nro_cuota;
    ELSE
        DBMS_OUTPUT.PUT_LINE('No aplica condonación');
    END IF; 

    /*---------------------------------------------*/
    DBMS_OUTPUT.PUT_LINE('Generando nuevas cuotas...');

/*Generacion automatica de nuevas cuotas*/
    FOR i IN 1 .. v_cant_cuotas LOOP
/*Se calcula el monto de la nueva cuota aplicando la tasa de interes*/
    v_valor_nueva_cuota :=
        v_ult_valor_cuota + (v_ult_valor_cuota * v_tasa_interes);

    DBMS_OUTPUT.PUT_LINE(
        'Nueva cuota ' || (v_ult_nro_cuota + i) ||
        ' | Fecha venc: ' || TO_CHAR(ADD_MONTHS(v_ult_fecha_venc, i),'DD-MM-YYYY') ||
        ' | Valor: ' || v_valor_nueva_cuota
    );

/*Se inserta la nueva cuota a la tabla CUOTA_CREDITO_CLIENTE*/
    INSERT INTO CUOTA_CREDITO_CLIENTE
    VALUES (
        v_nro_solic_credito,
        v_ult_nro_cuota + i,
        ADD_MONTHS(v_ult_fecha_venc, i),
        v_valor_nueva_cuota,
        NULL,
        NULL,
        NULL,
        NULL
    ); 

END LOOP;

    DBMS_OUTPUT.PUT_LINE('=== FIN PROCESO ===');

-- Manejo de excepciones
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('ERROR: Cliente o crédito no encontrado');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;

-- Consultas sql para corroborar el resultado esperado
/*
SELECT * FROM CUOTA_CREDITO_CLIENTE
WHERE NRO_SOLIC_CREDITO = 2001
ORDER BY NRO_CUOTA ASC

SELECT * FROM CUOTA_CREDITO_CLIENTE
WHERE NRO_SOLIC_CREDITO = 3004;

SELECT * FROM CUOTA_CREDITO_CLIENTE
WHERE NRO_SOLIC_CREDITO = 2004;

*/