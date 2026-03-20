/*
* NombreProgra.asm
*
* Creado: Programación de microcontroladores
* Autor : Samuel Estrada   24381
* Descripción: Codigo del proyecto
*/
/****************************************/
// Encabezado (Definición de Registros, Variables y Constantes)
.include "M328PDEF.inc"     // Include definitions specific to ATMega328P
.dseg
.org    SRAM_START
//variable_name:     .byte   1   // Memory alocation for variable_name:     .byte   (byte size)

disp_sel_var: .byte 1   //selector de display activo para mux (0-3)
guardar_sreg: .byte 1 //servira para guardar el sreg en las interrupciones
estado_alarma: .byte 1 //se pone 1 cuando esta sonando la alarma
campo_seleccion: .byte 1 //servira para los botones que elgiran las horas/dias = 0 y los minutos/meses = 1
alarma_silenciada: .byte 1 // encargada para apagar la alarma 

.cseg

//  Vectores de las interrupciones
.org 0x0000
	rjmp RESET
.org PCI1addr          // PCINT1 puerto C
    rjmp ISR_BOTONES
.org OC1Aaddr          // Timer1 compare A 
    rjmp ISR_TIMER1_1SEG
.org OVF0addr          // Timer0 overflow multiplexacion
    rjmp ISR_MULTIPLEXACION
RESET:

cli

 /****************************************/
// Configuración de la pila
LDI     R16, LOW(RAMEND)
OUT     SPL, R16
LDI     R16, HIGH(RAMEND)
OUT     SPH, R16
/****************************************/

//definir variables
.def temp     = r16   // temporal de uso general
.def modo     = r17   // estado/modo 
.def seg      = r18   // segundos 
.def minuto   = r19   // minutos  
.def hora     = r20   // horas   
.def dia      = r21   // dia     
.def mes      = r22   // mes     
.def alarma_minuto   = r23   // alarma minutos 
.def alarma_hora  = r24   // alarma horas   
.def aux      = r25   // variable auxiliar

// registros bajos 
.def digito_actual   = r15   // muestra los digitos de 0-9 
.def cnt_decenas   = r14   // contador de decenas
.def val_dec_uni   = r13   // valor de trabajo para decenas y unidades




//Uso del puerto D para displays: desactivar serial y definir salidas 
ldi temp, 0x00
sts UCSR0B, temp //Desactivas usart
ldi temp, 0xFF
out DDRD, temp    //los pines son salidas 
out PORTD, temp   // inicia apagado debido al display anodo comun

//Configuracion para el puerto B
//pines de salidas para los transistores para hacer la multiplexacion
sbi DDRB, PB0
sbi DDRB, PB1
sbi DDRB, PB2
sbi DDRB, PB3
sbi DDRB, PB4

//pin para el led que titila 
sbi DDRB, PB5

//Mantener los bits apagados
clr temp
out PORTB, temp


//Puerto C para botones
//Boton para estado de modo
cbi DDRC, PC1
sbi PORTC, PC1
//boton para incremento
cbi DDRC, PC2
sbi PORTC, PC2
//boton para decremento
cbi DDRC, PC3
sbi PORTC, PC3
//Boton para configurar los displays de horas/dias
cbi DDRC, PC4
sbi PORTC, PC4
//boton para configuras los displays de minutos/meses
cbi DDRC, PC5
sbi PORTC, PC5

//salida de buzzer 
sbi DDRC, PC0
cbi PORTC, PC0


//Configuracion del timer1 para contar tiempo real
clr temp
sts TCCR1A, temp

ldi temp, (1<<WGM12)|(1<<CS12)|(1<<CS10)
sts TCCR1B, temp

ldi temp, HIGH(15624)
sts OCR1AH, temp

ldi temp, LOW(15624)
sts OCR1AL, temp

ldi temp, (1<<OCIE1A)
sts TIMSK1, temp


//Configuracion timer0 normal con prescaler de 64, para la multiplexacion de los displays 
ldi temp, (1<<CS01)|(1<<CS00)
out TCCR0B, temp

ldi temp, (1<<TOIE0)
sts TIMSK0, temp

//interrupcion de boton 
ldi temp, (1<<PCIE1)
sts PCICR, temp

ldi temp, (1<<PCINT9)|(1<<PCINT10) |(1<<PCINT11) |(1<<PCINT12) |(1<<PCINT13) //m328p    
sts PCMSK1, temp

//Limpieza de variables
clr seg
clr minuto
clr hora
ldi dia, 1   //Inicia en 1 para que no empiece en 0, dia 01
ldi mes, 1   //Inicia en 1 para que no empiece en 0, mes 01
clr alarma_minuto
clr alarma_hora
clr modo

ldi temp, 0
sts disp_sel_var, temp
sts estado_alarma, temp
sts campo_seleccion, temp 

//Interrupcion global
sei

/****************************************/
// Loop Infinito
MAIN_LOOP:
	rcall ACTUALIZAR_LED_MODO
	rcall VERIFICAR_ALARMA
	rjmp MAIN_LOOP

/****************************************/
// NON-Interrupt subroutines

// LED: apagado = modo hora/fecha, encendido = modificar hora/fecha, titilando = alarma
ACTUALIZAR_LED_MODO:
    cpi modo, 4
    breq ALARMA_SALTAR_PARPADEO  // en el modo alarma el parpadeo lo maneja el timer
    cpi modo, 2
    brsh ENCENDER_LED_MODO      //para el modo 2 y 3 modificar hora/fecha la led se mantiene encendida
    cbi PORTB, PB5              //modo 0 y 1 mostrar hora/fecha, led apagado
    ret

ENCENDER_LED_MODO:
    sbi PORTB, PB5
    ret

ALARMA_SALTAR_PARPADEO:
    ret


VERIFICAR_ALARMA:
    cpi modo, 0
    brne ALARMA_APAGAR   

    cp hora, alarma_hora
    brne ALARMA_APAGAR
    cp minuto, alarma_minuto
    brne ALARMA_APAGAR

    // hora y minutos coinciden y verificar si ya fue silenciada la alarma 
    lds temp, alarma_silenciada
    tst temp
    brne ALARMA_FIN             // Ya fue silenciada 

    // no se apago se mantiene encendido el buzzer
    sbi PORTC, PC0
    ldi temp, 1
    sts estado_alarma, temp
    ret

ALARMA_APAGAR:
    // hora y minutos ya no son iguales, se apaga la alarma
    cbi PORTC, PC0
    clr temp
    sts estado_alarma, temp
    sts alarma_silenciada, temp // resetea para cuando vuelva a coincidir
ALARMA_FIN:
    ret


OBTENER_MAXIMO_DIAS:
    cpi mes, 2                  // febrero
    breq DIAS_FEBRERO
    cpi mes, 4                  // abril
    breq DIAS_30
    cpi mes, 6                  //junio
    breq DIAS_30
    cpi mes, 9                  // septiembre
    breq DIAS_30
    cpi mes, 11                 //noviembre
    breq DIAS_30
    ldi aux, 32                 //meses de 31 dias 
    ret

DIAS_FEBRERO:
    ldi aux, 29                 // febrero de 28 dias
    ret

DIAS_30:
    ldi aux, 31                 //meses de 30 dias 
    ret

/****************************************/
// Interrupt routines

ISR_BOTONES:
    push temp
    in temp, SREG
    push temp
    push aux

    in aux, PINC                // Leer estado de todos los pines del puerto C

    //apagar el buzzer con cualquiera de los 5 botones y alarma silenciada 
    cbi PORTC, PC0
    clr temp
    sts estado_alarma, temp
    ldi temp, 1
    sts alarma_silenciada, temp

    //boton 1 modo
    sbrs aux, 1                 //salta cuando aux esta en 1, 0 es porque esta presionado y entra a modo
    rjmp ISR_BOTON_MODO
    rjmp ISR_BOTONES_OTROS      // revisar los demas botones 

ISR_BOTON_MODO:
    inc modo                //avance de los modos 
    cpi modo, 5
    brlo ISR_MODO_VALIDO
    clr modo
ISR_MODO_VALIDO:
    rjmp FIN_ISR_BOTONES        // se mantiene boton de modo como el unico capaz de cambiar el modo

ISR_BOTONES_OTROS:

    //boton de pc4, revisa si se va amodificar los primeros 2 displays 
    sbrs aux, 4
    rjmp ISR_SELECCIONAR_CAMPO_IZQUIERDO
    rjmp ISR_REVISAR_CAMPO_DERECHO

ISR_SELECCIONAR_CAMPO_IZQUIERDO:
    clr temp
    sts campo_seleccion, temp   //si esta seleccionado el pc4
    rjmp ISR_REVISAR_SUMA

ISR_REVISAR_CAMPO_DERECHO:
    
	// boton de pc5, revisa si se modificaran los otros 2
    sbrs aux, 5
    rjmp ISR_SELECCIONAR_CAMPO_DERECHO  
    rjmp ISR_REVISAR_SUMA

ISR_SELECCIONAR_CAMPO_DERECHO:
    ldi temp, 1
    sts campo_seleccion, temp           // si esta seleccionado el pc5

ISR_REVISAR_SUMA:
    //boton de suma
    sbrs aux, 2
    rjmp ISR_EJECUTAR_SUMA
    rjmp ISR_REVISAR_RESTA

//direccionara dependiedo el modo en que va sumar hora/fecha/alarma
ISR_EJECUTAR_SUMA:
    cpi modo, 2
    breq ISR_SUMA_HORA  
    cpi modo, 3
    breq ISR_SUMA_FECHA
    cpi modo, 4
    breq ISR_SUMA_ALARMA
    rjmp ISR_REVISAR_RESTA      //salta si ninguno coincide para hora /fecha 

ISR_SUMA_HORA:
    lds temp, campo_seleccion
    tst temp
    brne ISR_SUMA_HORA_MINUTO
    //incrementar hora
    inc hora
    cpi hora, 24
    brlo ISR_REVISAR_RESTA
    clr hora
    rjmp ISR_REVISAR_RESTA

ISR_SUMA_HORA_MINUTO:
    //incrementar minuto
    inc minuto
    cpi minuto, 60
    brlo ISR_REVISAR_RESTA
    clr minuto
    rjmp ISR_REVISAR_RESTA

ISR_SUMA_FECHA:
    lds temp, campo_seleccion
    tst temp
    brne ISR_SUMA_FECHA_MES
    //incrementar dias pero depende del mes
    cpi mes, 2
    breq ISR_SUMA_DIA_FEBRERO
    cpi mes, 4
    breq ISR_SUMA_DIA_30DIAS
    cpi mes, 6
    breq ISR_SUMA_DIA_30DIAS
    cpi mes, 9
    breq ISR_SUMA_DIA_30DIAS
    cpi mes, 11
    breq ISR_SUMA_DIA_30DIAS
    ldi aux, 32
    rjmp ISR_SUMA_DIA_CONTINUAR
ISR_SUMA_DIA_FEBRERO:
    ldi aux, 29
    rjmp ISR_SUMA_DIA_CONTINUAR
ISR_SUMA_DIA_30DIAS:
    ldi aux, 31
ISR_SUMA_DIA_CONTINUAR:
    inc dia
    cp dia, aux
    brlo ISR_REVISAR_RESTA
    ldi dia, 1                       //mantiene dias en 01
    rjmp ISR_REVISAR_RESTA

ISR_SUMA_FECHA_MES:
    //incorementar meses
    inc mes
    cpi mes, 13
    brlo ISR_REVISAR_RESTA
    ldi mes, 1                 //mantien en 01 el mes
    rjmp ISR_REVISAR_RESTA

ISR_SUMA_ALARMA:
    lds temp, campo_seleccion
    tst temp
    brne ISR_SUMA_ALARMA_MINUTO
    //incrementar la hora de la alarma
    inc alarma_hora
    cpi alarma_hora, 24
    brlo ISR_REVISAR_RESTA
    clr alarma_hora
    rjmp ISR_REVISAR_RESTA

ISR_SUMA_ALARMA_MINUTO:
    //incorementar minuto de la alarma 
    inc alarma_minuto
    cpi alarma_minuto, 60
    brlo ISR_REVISAR_RESTA
    clr alarma_minuto

ISR_REVISAR_RESTA:
    //boton de resta 
    sbrs aux, 3
    rjmp ISR_EJECUTAR_RESTA
    rjmp FIN_ISR_BOTONES

ISR_EJECUTAR_RESTA:
    cpi modo, 2
    breq ISR_RESTA_HORA
    cpi modo, 3
    breq ISR_RESTA_FECHA
    cpi modo, 4
    breq ISR_RESTA_ALARMA
    rjmp FIN_ISR_BOTONES        //salta si no coinciden con los de arriba

ISR_RESTA_HORA:
    lds temp, campo_seleccion
    tst temp
    brne ISR_RESTA_HORA_MINUTO
    //decrementar hora 
    tst hora
    brne ISR_RESTA_HORA_DECREMENTAR
    ldi hora, 23                       //es para pasar de 00 a 23
    rjmp FIN_ISR_BOTONES
ISR_RESTA_HORA_DECREMENTAR:
    dec hora
    rjmp FIN_ISR_BOTONES

ISR_RESTA_HORA_MINUTO:
    ; Decrementar minuto
    tst minuto
    brne ISR_RESTA_MINUTO_DECREMENTAR
    ldi minuto, 59                        //pasar de 00 a 59
    rjmp FIN_ISR_BOTONES
ISR_RESTA_MINUTO_DECREMENTAR:
    dec minuto
    rjmp FIN_ISR_BOTONES

ISR_RESTA_FECHA:
    lds temp, campo_seleccion
    tst temp
    brne ISR_RESTA_FECHA_MES
    //decremento de dias
    cpi dia, 1                         //si es diferente a 1, resta normal los dias
    brne ISR_RESTA_DIA_DECREMENTAR
    //si dia es = 1, se coloca en aux el valor del ultimo dia del mes 
    cpi mes, 2
    breq ISR_RESTA_DIA_FEBRERO
    cpi mes, 4
    breq ISR_RESTA_DIA_30DIAS
    cpi mes, 6
    breq ISR_RESTA_DIA_30DIAS
    cpi mes, 9
    breq ISR_RESTA_DIA_30DIAS
    cpi mes, 11
    breq ISR_RESTA_DIA_30DIAS
    ldi aux, 32
    rjmp ISR_RESTA_DIA_CONTINUAR
ISR_RESTA_DIA_FEBRERO:
    ldi aux, 29
    rjmp ISR_RESTA_DIA_CONTINUAR
ISR_RESTA_DIA_30DIAS:
    ldi aux, 31
ISR_RESTA_DIA_CONTINUAR:
    mov dia, aux
    dec dia               // se coloca 29,31,32 y al restar queda 28, 30, 31 (ultimo dia de febrero)
    rjmp FIN_ISR_BOTONES
ISR_RESTA_DIA_DECREMENTAR:
    dec dia
    rjmp FIN_ISR_BOTONES

ISR_RESTA_FECHA_MES:
    //decrementar mes
    cpi mes, 1
    brne ISR_RESTA_MES_DECREMENTAR
    ldi mes, 12
    rjmp FIN_ISR_BOTONES
ISR_RESTA_MES_DECREMENTAR:
    dec mes
    rjmp FIN_ISR_BOTONES

ISR_RESTA_ALARMA:
    lds temp, campo_seleccion
    tst temp
    brne ISR_RESTA_ALARMA_MINUTO
    //decrementar las horas de la alarma
    tst alarma_hora
    brne ISR_RESTA_ALARMA_HORA_DECREMENTAR
    ldi alarma_hora, 23
    rjmp FIN_ISR_BOTONES
ISR_RESTA_ALARMA_HORA_DECREMENTAR:
    dec alarma_hora
    rjmp FIN_ISR_BOTONES

ISR_RESTA_ALARMA_MINUTO:
    //decrementar minutos de la alarma
    tst alarma_minuto
    brne ISR_RESTA_ALARMA_MINUTO_DECREMENTAR
    ldi alarma_minuto, 59        //de 00 pasa a 59
    rjmp FIN_ISR_BOTONES
ISR_RESTA_ALARMA_MINUTO_DECREMENTAR:
    dec alarma_minuto

FIN_ISR_BOTONES:
    pop aux
    pop temp
    out SREG, temp
    pop temp
    reti


ISR_TIMER1_1SEG:
    push temp
    in temp, SREG
    push temp
    push aux

    sbi PINB, PB4               //enciende y apaga las leds en paralelo 1s

    //notifica el modo alarma haciendo que el led de pb5 titile, mencionado arriba
    cpi modo, 4
    brne T1_SIN_PARPADEO
    sbi PINB, PB5   //prende el led
T1_SIN_PARPADEO:

    //contar segundos 
    inc seg
    cpi seg, 60
    brne T1_FIN
    clr seg

    //contar minutos 
    inc minuto
    cpi minuto, 60
    brne T1_FIN
    clr minuto

    //contar horas
    inc hora
    cpi hora, 24
    brne T1_FIN
    clr hora

    //contar dias, misma tabla vista anteriormente
    cpi mes, 2
    breq T1_DIAS_FEBRERO
    cpi mes, 4
    breq T1_DIAS_30DIAS
    cpi mes, 6
    breq T1_DIAS_30DIAS
    cpi mes, 9
    breq T1_DIAS_30DIAS
    cpi mes, 11
    breq T1_DIAS_30DIAS
    ldi aux, 32
    rjmp T1_INCREMENTAR_DIA
T1_DIAS_FEBRERO:
    ldi aux, 29
    rjmp T1_INCREMENTAR_DIA
T1_DIAS_30DIAS:
    ldi aux, 31
T1_INCREMENTAR_DIA:
    inc dia
    cp dia, aux
    brlo T1_FIN                 // 31 < 32, enero, 32 = 32, pasa a ldi, 1 colocando dia en 01
    ldi dia, 1                  //se reinicia emepzando en 1

    //sumar mes, se llega cuando se acaban los dias del mes, y toca uno nuevo
    inc mes
    cpi mes, 13
    brne T1_FIN
    ldi mes, 1

T1_FIN:
    pop aux
    pop temp
    out SREG, temp
    pop temp
    reti


ISR_MULTIPLEXACION:
    push temp
    in temp, SREG
    push temp
    push aux
    push digito_actual
    push cnt_decenas
    push val_dec_uni
    push ZL
    push ZH

    //apagar transistores, pin 0,1,2,3 (menos significativos), los otros bits contiene las leds que se deben
	//mantener encendidas 
    in temp, PORTB
    andi temp, 0xF0
    out PORTB, temp

    lds aux, disp_sel_var      //leer el display que se esta actualizando 

    ; Seleccionar contenido segun modo actual
    cpi modo, 0
    breq MUX_HORA                //no se toman en cuenta los botones 
    cpi modo, 1
    breq MUX_FECHA              //no se toman en cuenta los botones
    cpi modo, 2
    breq MUX_HORA               //configuras horas, se toman en cuenta los botones 
    cpi modo, 3
    breq MUX_FECHA              //configurar fecha, se toman en cuenta los botones
    rjmp MUX_ALARMA             // mostrar la alarma

//mostrar horas
// aux=0= decenas minuto, aux=1 = unidades minuto, aux=2= decenas hora, aux=3= unidades hora / asi se tienen conectados los trnasistores
MUX_HORA:
    cpi aux, 0
    breq MH_DECENAS_MINUTO
    cpi aux, 1
    breq MH_UNIDADES_MINUTO
    cpi aux, 2
    breq MH_DECENAS_HORA
    rjmp MH_UNIDADES_HORA

//rutina para mostrar en los displays, consisten en contar nuemero de decenas y residuos
MH_DECENAS_MINUTO:
    clr cnt_decenas
    mov val_dec_uni, minuto
MH_DECENAS_MINUTO_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MH_DECENAS_MINUTO_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    inc cnt_decenas
    rjmp MH_DECENAS_MINUTO_LOOP
MH_DECENAS_MINUTO_FIN:
    mov digito_actual, cnt_decenas
    rjmp MUX_ENVIAR

MH_UNIDADES_MINUTO:
    mov val_dec_uni, minuto
MH_UNIDADES_MINUTO_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MH_UNIDADES_MINUTO_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    rjmp MH_UNIDADES_MINUTO_LOOP
MH_UNIDADES_MINUTO_FIN:
    mov digito_actual, val_dec_uni
    rjmp MUX_ENVIAR

MH_DECENAS_HORA:
    clr cnt_decenas
    mov val_dec_uni, hora
MH_DECENAS_HORA_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MH_DECENAS_HORA_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    inc cnt_decenas
    rjmp MH_DECENAS_HORA_LOOP
MH_DECENAS_HORA_FIN:
    mov digito_actual, cnt_decenas
    rjmp MUX_ENVIAR

MH_UNIDADES_HORA:
    mov val_dec_uni, hora
MH_UNIDADES_HORA_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MH_UNIDADES_HORA_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    rjmp MH_UNIDADES_HORA_LOOP
MH_UNIDADES_HORA_FIN:
    mov digito_actual, val_dec_uni
    rjmp MUX_ENVIAR

//mostrar fehca 
// aux=0= decenas mes, aux=1= unidades mes, aux=2= decenas dia, aux=3= unidades dia
MUX_FECHA:
    cpi aux, 0
    breq MF_DECENAS_MES
    cpi aux, 1
    breq MF_UNIDADES_MES
    cpi aux, 2
    breq MF_DECENAS_DIA
    rjmp MF_UNIDADES_DIA

//Rutinas para mostrar, cuenta nuemero de decenas y residuo menor a 10
MF_DECENAS_MES:
    clr cnt_decenas
    mov val_dec_uni, mes
MF_DECENAS_MES_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MF_DECENAS_MES_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    inc cnt_decenas
    rjmp MF_DECENAS_MES_LOOP
MF_DECENAS_MES_FIN:
    mov digito_actual, cnt_decenas
    rjmp MUX_ENVIAR

MF_UNIDADES_MES:
    mov val_dec_uni, mes
MF_UNIDADES_MES_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MF_UNIDADES_MES_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    rjmp MF_UNIDADES_MES_LOOP
MF_UNIDADES_MES_FIN:
    mov digito_actual, val_dec_uni
    rjmp MUX_ENVIAR

MF_DECENAS_DIA:
    clr cnt_decenas
    mov val_dec_uni, dia
MF_DECENAS_DIA_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MF_DECENAS_DIA_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    inc cnt_decenas
    rjmp MF_DECENAS_DIA_LOOP
MF_DECENAS_DIA_FIN:
    mov digito_actual, cnt_decenas
    rjmp MUX_ENVIAR

MF_UNIDADES_DIA:
    mov val_dec_uni, dia
MF_UNIDADES_DIA_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MF_UNIDADES_DIA_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    rjmp MF_UNIDADES_DIA_LOOP
MF_UNIDADES_DIA_FIN:
    mov digito_actual, val_dec_uni
    rjmp MUX_ENVIAR

//modo alarma
//misma configuracion de hora, solo cambian las variables usadas 
MUX_ALARMA:
    cpi aux, 0
    breq MA_DECENAS_MINUTO
    cpi aux, 1
    breq MA_UNIDADES_MINUTO
    cpi aux, 2
    breq MA_DECENAS_HORA
    rjmp MA_UNIDADES_HORA

MA_DECENAS_MINUTO:
    clr cnt_decenas
    mov val_dec_uni, alarma_minuto
MA_DECENAS_MINUTO_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MA_DECENAS_MINUTO_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    inc cnt_decenas
    rjmp MA_DECENAS_MINUTO_LOOP
MA_DECENAS_MINUTO_FIN:
    mov digito_actual, cnt_decenas
    rjmp MUX_ENVIAR

MA_UNIDADES_MINUTO:
    mov val_dec_uni, alarma_minuto
MA_UNIDADES_MINUTO_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MA_UNIDADES_MINUTO_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    rjmp MA_UNIDADES_MINUTO_LOOP
MA_UNIDADES_MINUTO_FIN:
    mov digito_actual, val_dec_uni
    rjmp MUX_ENVIAR

MA_DECENAS_HORA:
    clr cnt_decenas
    mov val_dec_uni, alarma_hora
MA_DECENAS_HORA_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MA_DECENAS_HORA_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    inc cnt_decenas
    rjmp MA_DECENAS_HORA_LOOP
MA_DECENAS_HORA_FIN:
    mov digito_actual, cnt_decenas
    rjmp MUX_ENVIAR

MA_UNIDADES_HORA:
    mov val_dec_uni, alarma_hora
MA_UNIDADES_HORA_LOOP:
    mov temp, val_dec_uni
    cpi temp, 10
    brlo MA_UNIDADES_HORA_FIN
    ldi temp, 10
    sub val_dec_uni, temp
    rjmp MA_UNIDADES_HORA_LOOP
MA_UNIDADES_HORA_FIN:
    mov digito_actual, val_dec_uni

//enviar los segmentos a los displays 
MUX_ENVIAR:
    ldi ZL, low(TABLA<<1)
    ldi ZH, high(TABLA<<1)
    clr temp
    add ZL, digito_actual
    adc ZH, temp
    lpm temp, Z                 //lee los patrones de la tabla del final
    out PORTD, temp             //lo envia al puerto que tiene los displays 

    //se seleciciona el display que corresponde 
    lds aux, disp_sel_var
    in temp, PORTB
    cpi aux, 0
    breq ACTIVAR_DISPLAY_DECENAS_MINUTO
    cpi aux, 1
    breq ACTIVAR_DISPLAY_UNIDADES_MINUTO
    cpi aux, 2
    breq ACTIVAR_DISPLAY_DECENAS_HORA
    rjmp ACTIVAR_DISPLAY_UNIDADES_HORA

//prender los displays 
ACTIVAR_DISPLAY_DECENAS_HORA:
    ori temp, (1<<PB3)
    rjmp MUX_TRANSISTOR
ACTIVAR_DISPLAY_UNIDADES_HORA:
    ori temp, (1<<PB2)
    rjmp MUX_TRANSISTOR
ACTIVAR_DISPLAY_DECENAS_MINUTO:
    ori temp, (1<<PB1)
    rjmp MUX_TRANSISTOR
ACTIVAR_DISPLAY_UNIDADES_MINUTO:
    ori temp, (1<<PB0)

MUX_TRANSISTOR:
    out PORTB, temp

    //avanzar display y limitarlo a cuente de 0 a 3 
    lds aux, disp_sel_var
    inc aux
    andi aux, 0x03
    sts disp_sel_var, aux

    pop ZH
    pop ZL
    pop val_dec_uni
    pop cnt_decenas
    pop digito_actual
    pop aux
    pop temp
    out SREG, temp
    pop temp
    reti

/****************************************/
//Tabla de pines para los segmentos, uso de anodo comun, 0 on y 1 off
TABLA:
    .db 0b10000001, 0b11001111  ; 0, 1
    .db 0b00010011, 0b00000111  ; 2, 3
    .db 0b01001101, 0b00100101  ; 4, 5
    .db 0b00100001, 0b10001101  ; 6, 7
    .db 0b00000001, 0b00000101  ; 8, 9


//referencia: cloude usado para correccion de errores y logica de rutinas