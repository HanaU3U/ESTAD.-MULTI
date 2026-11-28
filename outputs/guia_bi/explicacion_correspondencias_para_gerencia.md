# Análisis de correspondencias explicado para un gerente de banco

Piensa que tenemos **30.000 fichas de clientes** sobre una mesa. Cada ficha dice su edad, cupo, educación y comportamiento de pago. Queremos encontrar patrones para organizar la revisión de la cartera.

Desde el punto 7, las cifras responden a tres preguntas: **¿hay un patrón?, ¿cómo lo dibujamos?, ¿qué tan bien lo muestra el dibujo?**

## 7. Chi-cuadrado: «¿Lo que estamos viendo parece una coincidencia?»

Encontramos **1.319 clientes con cupo bajo y atraso de dos meses o más**.

Si cupo y atraso no tuvieran relación, teniendo en cuenta cuántas personas hay en cada grupo, esperaríamos aproximadamente **801**.

Hay una diferencia considerable. El chi-cuadrado hace esa comparación para **todas las combinaciones de cupo y pago**, y reúne las diferencias en un solo número: **3.210,50**.

Como gerente, **no necesitas interpretar ese número directamente**. Su utilidad es permitirnos concluir:

> «Los cupos y los estados de pago presentan una asociación que difícilmente explicaríamos solo por variación al azar, bajo los supuestos de la prueba».

Eso **no demuestra que un cupo bajo cause atrasos**.

El llamado *p-valor* ayuda a hacer esa comprobación. Los *12 grados de libertad* son un ajuste técnico según el tamaño de la tabla; no representan clientes ni niveles de riesgo.

## 8. V de Cramér: «Bien, hay una relación… ¿pero es suficientemente fuerte?»

Encontrar una relación no significa que permita tomar buenas decisiones por sí sola.

Imagínate que observamos que los clientes de cierto grupo se atrasan un poco más. Con 30.000 personas, podemos detectar incluso diferencias pequeñas.

La V de Cramér ayuda a distinguir **“hay una relación”** de **“la relación es fuerte”**.

El resultado fue **0,189**, en una escala que va de 0 a 1. Está bastante más cerca de cero que de uno.

Para ti significa:

> «El cupo aporta una pista sobre el comportamiento de pago, pero no basta para decidir a quién revisar».

**No significa que haya un 18,9 % de riesgo.**

## 9. El 97,3 % del análisis simple: «¿Podemos resumir ese patrón en un dibujo sencillo?»

En el análisis simple miramos únicamente **cupo y estado de pago**.

Encontramos que casi todo el patrón de asociación puede organizarse en una sola dirección: de un lado quedan determinadas combinaciones y del otro, combinaciones diferentes.

El **97,3 %** dice que esa dirección resume casi toda la asociación de esa tabla.

Piensa en fotografiar objetos colocados casi en una fila: una vista bien elegida permite ver prácticamente toda su distribución.

Para ti significa:

> «La relación entre cupo y estado de pago tiene una estructura bastante sencilla de mostrar».

**No significa que podamos identificar al 97,3 % de los clientes que incumplirán.** Estamos resumiendo asociaciones, no midiendo aciertos de una predicción.

## 10. Correspondencias múltiples: «¿Qué pasa cuando miramos varias características al mismo tiempo?»

Ahora incluimos:

- Cupo.
- Edad.
- Educación.
- Estado civil.
- Sexo.
- Estado de pago reciente.

El análisis revisa qué categorías suelen aparecer en los mismos clientes y busca una manera de organizar esas asociaciones.

Por ejemplo, puede encontrar que ciertos niveles de cupo aparecen más ligados a determinados grupos de edad o estados de pago.

**El resultado es un mapa de categorías, no un mapa de clientes individuales.** El punto «Cupo alto» representa una categoría compartida por muchas personas.

## 11. Las posiciones de los puntos: «¿Qué significa estar a la izquierda, arriba o cerca de otro punto?»

La posición resume cómo se relaciona una categoría con todas las demás.

Los números de los ejes —como −0,84 o 0,91— funcionan como **coordenadas de un mapa**. Sirven para ubicar los puntos.

No son dinero, edad ni probabilidad de incumplimiento.

Y hay una precaución fundamental: **este mapa comprime mucha información en una superficie plana**. Dos puntos pueden verse próximos porque estamos viendo solamente una parte del patrón.

Para ti:

> «La cercanía puede sugerir una asociación que conviene investigar, pero no basta para afirmar que esos clientes pagarán o dejarán de pagar».

Además, avanzar a la derecha en el eje llamado «cupo y edad» **no significa que cada cliente sea simultáneamente más rico y mayor**. El nombre resume las características que más se relacionan con ese eje.

## 12. El 20,23 % del mapa: «¿Cuánta información estamos viendo?»

El mapa múltiple tiene que resumir muchas relaciones entre seis características.

Al utilizar solamente dos ejes, muestra **el 20,23 % de la variación que mide el método**.

Imagina fotografiar una habitación desde una sola esquina: ves una parte, pero hay cosas que quedan fuera o se superponen.

Para ti significa:

> «Este mapa ofrece una vista parcial de los perfiles. No deberíamos tomar una decisión de crédito solamente mirándolo».

No significa que el análisis tenga un 20,23 % de aciertos. **Es cobertura del dibujo, no precisión predictiva.**

## 13. Entonces, ¿por qué también aparece un 96,22 %?

Porque existe otra forma de calcular cuánto resume el mapa, después de aplicar un ajuste estadístico a la medida original.

La comparación sería:

- **20,23 %:** cuánto recoge el dibujo usando la medida original.
- **96,22 %:** cuánto recoge usando una medida ajustada, que cambia el peso de las distintas direcciones.

El segundo porcentaje **no recupera mágicamente lo que el dibujo no muestra**. Tampoco garantiza que todos los puntos estén bien representados.

Como gerente, no necesitas trabajar con ese porcentaje ajustado para decidir. Lo importante es preguntar:

> «¿El mapa representa bien las categorías sobre las que están sacando conclusiones?»

Esa pregunta se responde con la medida del punto 16.

## 14. Eta cuadrado: «¿Qué características explican cómo se organiza cada eje?»

Sirve para ponerles un nombre comprensible a los ejes.

Si los grupos de cupo quedan bastante separados horizontalmente, el cupo está muy relacionado con el eje horizontal.

En sus resultados:

- El **eje horizontal** está especialmente relacionado con **cupo y edad**.
- El **eje vertical**, con **educación, edad y estado civil**.

Los valores como **0,49 para cupo** ayudan al analista a identificar esa relación.

Para ti, la traducción es:

> «Este eje distingue principalmente perfiles con diferentes cupos y edades».

**No significa que el cupo explique el 49 % del incumplimiento.** Se refiere a la organización del mapa.

## 15. Contribución: «¿Qué categorías influyeron más en la construcción del dibujo?»

No todas las categorías tienen la misma influencia sobre los ejes.

En el eje horizontal, la categoría **21–29 años** tiene una contribución cercana al **19 %**. Eso indica que participa bastante en definir esa dirección del mapa.

Piensa en varias personas acomodando una mesa: algunas influyen más que otras en la posición final.

Para ti significa:

> «Los clientes de 21–29 años tienen un papel importante en el patrón que resume este eje».

**No significa que tengan un 19 % de riesgo**, ni que expliquen el 19 % de los incumplimientos.

## 16. Cos²: «¿Qué tan fiel es la posición que estoy viendo?»

Esta es la medida clave para no sobreinterpretar el gráfico.

Imagina que el mapa es una fotografía y cada categoría es un objeto:

- Algunos objetos se ven claramente.
- Otros quedan casi ocultos o mal representados por el ángulo de la foto.

El cos² indica **qué tan bien aparece cada categoría en esta vista**.

En sus resultados:

| Categoría | Qué tan bien la representa el plano |
|---|---:|
| Edad de 21–29 años | Aproximadamente 60 % |
| Incumple | Aproximadamente 3,87 % |
| No incumple | Aproximadamente 3,87 % |

**Los puntos de incumplimiento están muy poco representados.**

Por eso, aunque «Cupo alto» parezca estar más cerca de «No incumple», la conclusión necesita comprobarse con los datos reales.

En este caso sí tenemos esa comprobación:

- Entre los clientes de **cupo bajo**, incumplió aproximadamente el **31,8 %**.
- Entre los de **cupo alto**, incumplió aproximadamente el **14 %**.

La evidencia más clara para esa comparación está en **las tasas observadas**, no en la cercanía de los puntos.

## 17. ¿Con qué debería quedarse el gerente?

| Pregunta del gerente | Dato que debe mirar |
|---|---|
| «¿Cuántos clientes de este grupo incumplieron?» | La tasa de incumplimiento del grupo. |
| «¿Qué combinaciones aparecen más de lo esperado?» | La matriz y sus residuos. |
| «¿Qué características suelen asociarse?» | El mapa, considerando sus límites. |
| «¿Puedo confiar en la posición de ese punto?» | Su calidad de representación: cos². |
| «¿Qué regla permite revisar menos clientes y encontrar más incumplimientos?» | La validación de las reglas, no el mapa de correspondencias. |

**El valor del análisis de correspondencias es ayudarnos a descubrir asociaciones y formular preguntas. Para decidir a quién revisar, debemos contrastarlas con tasas reales y con el desempeño de las reglas de revisión.**
