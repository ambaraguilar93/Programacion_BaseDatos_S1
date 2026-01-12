-- CASO 1
/*Bloque PL/SQL para calcular el beneficio de pesos extra
según el monto total de créditos del año anterior*/

-- Habilita la salida por consola
SET SERVEROUTPUT ON;

/*Declaración de variables BIND
  Valores que se ingreseran de forma parametrica al bloque */
-- Número interno del cliente
VARIABLE b_nro_cliente NUMBER
-- RUT del cliente
VARIABLE b_numrun NUMBER
VARIABLE b_dvrun  CHAR(1)
-- Límites máximos de los tramos
VARIABLE b_tramo1_max NUMBER
VARIABLE b_tramo2_max NUMBER
-- Peso base y pesos adicionales por tramo
VARIABLE b_peso_base     NUMBER
VARIABLE b_extra_tramo1  NUMBER
VARIABLE b_extra_tramo2  NUMBER
VARIABLE b_extra_tramo3  NUMBER

/*Asignacion de valores a las variables BIND antes de ejecutar el bloque.*/
/*Al ejecutar el bloque PL/SQL se debe hacer individualmente, ya que ejecutar 
todos los clientes sobreescribe la informacion, por eso es que estan comentados*/

--Cliente de prueba 1
EXEC :b_nro_cliente := 67;
EXEC :b_numrun := 21242003;
EXEC :b_dvrun  := '4';

--Cliente de prueba 2
--EXEC :b_nro_cliente := 85;
--EXEC :b_numrun := 22176845;
--EXEC :b_dvrun  := '2';

--Cliente de prueba 3
--EXEC :b_nro_cliente := 62;
--EXEC :b_numrun := 18858542;
--EXEC :b_dvrun  := '6';

--Cliente de prueba 4
--EXEC :b_nro_cliente := 41;
--EXEC :b_numrun := 21300628;
--EXEC :b_dvrun  := '2';

--Cliente de prueba 5
--EXEC :b_nro_cliente := 34;
--EXEC :b_numrun := 22558061;
--EXEC :b_dvrun  := '8';

EXEC :b_tramo1_max := 1000000;
EXEC :b_tramo2_max := 3000000;

EXEC :b_peso_base    := 1200;
EXEC :b_extra_tramo1 := 100;
EXEC :b_extra_tramo2 := 300;
EXEC :b_extra_tramo3 := 550;

-- Inicio del bloque PL/SQL

DECLARE 
/*Toma los valores de las variables BIND a variables locales PL/SQL, 
lo que permite su uso dentro del bloque.*/
-- Variables para datos del cliente
    v_nro_cliente CLIENTE.nro_cliente%TYPE;
    v_numrun CLIENTE.numrun%TYPE;
    v_dvrun CLIENTE.dvrun%TYPE;
    v_pnombre CLIENTE.pnombre%TYPE;
    v_snombre CLIENTE.snombre%TYPE;
    v_appaterno CLIENTE.appaterno%TYPE;
    v_apmaterno CLIENTE.apmaterno%TYPE;
    v_nombre_tipo_cliente TIPO_CLIENTE.nombre_tipo_cliente%TYPE;
    -- Variable para el monto total de créditos
    v_total_monto NUMBER;
    -- Variable acumuladora para calcular el beneficio
    v_puntos NUMBER := 0;
    -- Parámetros de tramos (desde BIND)
    p_tramo1_max NUMBER := :b_tramo1_max;
    p_tramo2_max NUMBER := :b_tramo2_max;
    -- Pesos adicionales por tramo
    p_extra_tramo1  NUMBER := :b_extra_tramo1;
    p_extra_tramo2  NUMBER := :b_extra_tramo2;
    p_extra_tramo3  NUMBER := :b_extra_tramo3;
    -- Peso base aplicado a todos los tramos
    p_peso_base      NUMBER := :b_peso_base;
    /*Divisor para el cálculo del beneficio
    Cada 100.000 pesos equivale a un bloque*/ 
    p_divisor_tramo  NUMBER := 100000;

BEGIN
/*Consulta SQL que obtiene los datos del cliente y suma los montos del año anterior*/
    SELECT c.nro_cliente,
           c.numrun,
           c.dvrun,
           c.pnombre,
           c.snombre,
           c.appaterno,
           c.apmaterno,
           tc.nombre_tipo_cliente,
           SUM(cc.monto_solicitado)
    INTO   v_nro_cliente,
           v_numrun,
           v_dvrun,
           v_pnombre,
           v_snombre,
           v_appaterno,
           v_apmaterno,
           v_nombre_tipo_cliente,
           v_total_monto
    FROM CLIENTE c
    JOIN TIPO_CLIENTE tc 
         ON c.cod_tipo_cliente = tc.cod_tipo_cliente
    JOIN CREDITO_CLIENTE cc 
         ON c.nro_cliente = cc.nro_cliente
    WHERE c.numrun = :b_numrun
      AND c.dvrun  = :b_dvrun
      AND EXTRACT(YEAR FROM cc.fecha_solic_cred) = EXTRACT(YEAR FROM SYSDATE) - 1
    GROUP BY c.nro_cliente, c.numrun, c.dvrun,
             c.pnombre, c.snombre,
             c.appaterno, c.apmaterno,
             tc.nombre_tipo_cliente;
             
    /*Evaluación de tramos y calculo del beneficio*/
    IF v_nombre_tipo_cliente = 'Trabajadores independientes' THEN
    
    -- Cliente Trabajador Independiente: aplica pesos extras por tramo
    IF v_total_monto <= p_tramo1_max THEN
        v_puntos := TRUNC(v_total_monto / p_divisor_tramo)
                    * (p_peso_base + p_extra_tramo1);

    ELSIF v_total_monto <= p_tramo2_max THEN
        v_puntos := TRUNC(v_total_monto / p_divisor_tramo)
                    * (p_peso_base + p_extra_tramo2);

    ELSE
        v_puntos := TRUNC(v_total_monto / p_divisor_tramo)
                    * (p_peso_base + p_extra_tramo3);
    END IF;

ELSE
    -- Otros tipos de cliente: solo peso base
    v_puntos := TRUNC(v_total_monto / p_divisor_tramo)
                * p_peso_base;
END IF;
    
    -- INSERT EN TABLA DE SALIDA
    INSERT INTO CLIENTE_TODOSUMA (
        nro_cliente,
        run_cliente,
        nombre_cliente,
        tipo_cliente,
        monto_solic_creditos,
        monto_pesos_todosuma
    )
    VALUES (
        v_nro_cliente,
        TO_CHAR(v_numrun, 'FM999G999G999','NLS_NUMERIC_CHARACTERS='',.''') || '-' || v_dvrun,
        v_pnombre || ' ' ||
        NVL(v_snombre || ' ', '') ||
        v_appaterno || ' ' ||
        v_apmaterno,
        v_nombre_tipo_cliente,
        v_total_monto,
        v_puntos
    );

    COMMIT;

    -- Salida por pantalla
    -- Para visualizar los datos que se estan recibiendo.
        DBMS_OUTPUT.PUT_LINE(
        'Cliente encontrado -> ' ||
        'Nro: ' || v_nro_cliente ||
        ' | RUN: ' || TO_CHAR(v_numrun, 'FM999G999G999','NLS_NUMERIC_CHARACTERS='',.''') || '-' || v_dvrun ||
        ' | Nombre: ' ||
        v_pnombre || ' ' ||
        NVL(v_snombre || ' ', '') ||
        v_appaterno || ' ' ||
        v_apmaterno ||
        ' | Tipo Cliente: ' || v_nombre_tipo_cliente ||
        ' | Monto solicitado: $' || TO_CHAR(v_total_monto, 'FM999G999G999', 'NLS_NUMERIC_CHARACTERS='',.''') ||
        ' | Puntos otorgados: ' || TO_CHAR(v_puntos, 'FM999G999G999', 'NLS_NUMERIC_CHARACTERS='',.''')
    );
    
-- Manejo de excepciones
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('No existe el cliente con ese número');
    WHEN TOO_MANY_ROWS THEN
        DBMS_OUTPUT.PUT_LINE('Existe más de un cliente con ese número');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Error inesperado: ' || SQLERRM);

END;

-- Consulta sql para corroborar el resultado esperado
-- SELECT * FROM CLIENTE_TODOSUMA;



