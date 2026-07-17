/* 
   PROJEKT:
   Optymalizacja kosztów zasilania kampusu uczelni z wykorzystaniem fotowoltaiki i magazynu energii

   Autorzy:
   Zuzanna Zaręba, Filip Bednorz

   Liniowy model optymalizacyjny bez zmiennych binarnych.*/

options nodate nonumber;
ods graphics on;


/* 
   1. Dane wejściowe

   hour   - godzina doby
   demand - D_t: zapotrzebowanie kampusu [kWh]
   pv     - PV_t: produkcja z fotowoltaiki [kWh]
   price  - c_t: cena zakupu energii z sieci [zł/kWh]

   Dane są przykładowymi danymi projektowymi przyjętymi w celu demonstracji działania modelu optymalizacyjnego.
*/

data work.energy_base;
    input hour demand pv price;
    datalines;
1   75   0    0.45
2   70   0    0.42
3   68   0    0.40
4   70   0    0.40
5   78   0    0.43
6   95   0    0.55
7   125  10   0.70
8   155  35   0.82
9   175  70   0.90
10  185  100  0.86
11  180  130  0.75
12  170  150  0.68
13  165  145  0.66
14  170  125  0.70
15  180  90   0.78
16  190  55   0.88
17  205  20   1.05
18  215  0    1.20
19  200  0    1.15
20  180  0    0.95
21  150  0    0.75
22  120  0    0.62
23  95   0    0.50
24  85   0    0.46
;
run;

title "Dane wejściowe - scenariusz bazowy";
proc print data=work.energy_base noobs;
run;
title;

/* 
   Makro rozwiązujące model dla wybranego scenariusza
   */

%macro solve_energy(
    scen=base,
    pv_factor=1,
    peak_factor=1,
    bmax=220
);
/* 
   Przygotowanie danych scenariusza
   */

    data work.energy_&scen;
        set work.energy_base;

        /* Modyfikacja produkcji fotowoltaicznej w scenariuszu */
        pv_s = pv * &pv_factor;

        /* Modyfikacja cen energii w scenariuszu */
        price_s = price;

        /*
           Przyjęto godziny szczytowe:7-9 oraz 17-20.
           W scenariuszu wysokich cen ceny w tych godzinach są mnożone przez peak_factor.
        */
        if hour in (7, 8, 9, 17, 18, 19, 20) then
            price_s = price_s * &peak_factor;
    run;


    /* Model optymalizacyjny */

    proc optmodel;

        /* Zbiór godzin */
        set T;

        /* Parametry godzinowe */
        number D{T};       /* zapotrzebowanie kampusu */
        number PV{T};      /* produkcja fotowoltaiczna */
        number c{T};       /* cena zakupu energii z sieci */

        /* Wczytanie danych do modelu */
        read data work.energy_&scen into T=[hour]
            D = demand
            PV = pv_s
            c = price_s;

        /* Parametry magazynu energii */
        number B0 = 80;          /* B^0 - początkowy stan magazynu [kWh] */
        number Bmin = 20;        /* Bmin - minimalny stan magazynu [kWh] */
        number Bmax = &bmax;     /* Bmax - maksymalna pojemność magazynu [kWh] */
        number Bend = 60;        /* Bend - minimalny stan końcowy [kWh] */
        number Cmax = 60;        /* Cmax - maksymalne ładowanie w godzinie [kWh] */
        number Rmax = 60;        /* Rmax - maksymalne rozładowanie w godzinie [kWh] */
        number eta_c = 0.95;     /* sprawność ładowania */
        number eta_d = 0.95;     /* sprawność rozładowywania */
        number alpha = 0.005;    /* techniczny koszt pracy magazynu */

        /* 
           Zmienne decyzyjne

           g_t = GridLoad
           h_t = GridBatt
           p_t = PVLoad
           q_t = PVBatt
           r_t = BattLoad
           s_t = SOC
           u_t = UnusedPV */

        var g{T} >= 0;       /* energia z sieci zużyta przez kampus */
        var h{T} >= 0;       /* energia z sieci skierowana do magazynu */
        var p{T} >= 0;       /* energia z PV zużyta przez kampus */
        var q{T} >= 0;       /* energia z PV skierowana do magazynu */
        var r{T} >= 0;       /* energia pobrana z magazynu przez kampus */
        var s{T} >= 0;       /* stan magazynu na koniec godziny */
        var u{T} >= 0;       /* niewykorzystana energia PV */

        /* 
           Funkcja celu

           min Z = suma c_t(g_t + h_t)
                   + alpha * suma(h_t + q_t + r_t)
            */

        min Z =
            sum {t in T} c[t] * (g[t] + h[t])
            +
            alpha * sum {t in T} (h[t] + q[t] + r[t]);

        /* 
           Ograniczenie 1:
           Bilans zapotrzebowania kampusu

           g_t + p_t + r_t = D_t
            */

        con DemandBalance {t in T}:
            g[t] + p[t] + r[t] = D[t];

        /* 
           Ograniczenie 2:
           Bilans energii z instalacji fotowoltaicznej

           p_t + q_t + u_t = PV_t
           */

        con PVBalance {t in T}:
            p[t] + q[t] + u[t] = PV[t];

        /* 
           Ograniczenie 3:
           Bilans magazynu energii dla pierwszej godziny

           s_1 = B^0 + eta_c(h_1 + q_1) - r_1 / eta_d
           */

        con BatteryBalanceFirst:
            s[1] = B0 + eta_c * (h[1] + q[1]) - r[1] / eta_d;

        /* 
           Ograniczenie 4:
           Bilans magazynu energii dla kolejnych godzin

           s_t = s_{t-1} + eta_c(h_t + q_t) - r_t / eta_d
           */

        con BatteryBalanceNext {t in T: t > 1}:
            s[t] = s[t-1] + eta_c * (h[t] + q[t]) - r[t] / eta_d;

        /* 
           Ograniczenie 5:
           Minimalny poziom energii w magazynie

           s_t >= Bmin
            */

        con SOC_Minimum {t in T}:
            s[t] >= Bmin;

        /* 
           Ograniczenie 6:
           Maksymalna pojemność magazynu

           s_t <= Bmax
           */

        con SOC_Maximum {t in T}:
            s[t] <= Bmax;

        /* 
           Ograniczenie 7:
           Minimalny końcowy stan magazynu

           s_24 >= Bend
            */

        con SOC_End:
            s[24] >= Bend;

        /* 
           Ograniczenie 8:
           Maksymalna ilość energii kierowanej do magazynu
           w jednej godzinie

           h_t + q_t <= Cmax
            */

        con ChargeLimit {t in T}:
            h[t] + q[t] <= Cmax;

        /* 
           Ograniczenie 9:
           Maksymalna ilość energii pobieranej z magazynu
           w jednej godzinie

           r_t <= Rmax
            */

        con DischargeLimit {t in T}:
            r[t] <= Rmax;

        /* Rozwiązanie modelu liniowego */
        solve with lp;

        create data work.solution_&scen from [hour]=T
            demand = D[hour]
            pv = PV[hour]
            price = c[hour]
            GridLoad = g[hour].sol
            GridBatt = h[hour].sol
            PVLoad = p[hour].sol
            PVBatt = q[hour].sol
            BattLoad = r[hour].sol
            SOC = s[hour].sol
            UnusedPV = u[hour].sol;

    quit;


    /* 
       Obliczenia pomocnicze dla scenariusza
        */

    data work.solution_&scen;
        set work.solution_&scen;

        length Scenario $32;
        Scenario = "&scen";

        GridTotal = GridLoad + GridBatt;
        PVUsed = PVLoad + PVBatt;
        Charge = GridBatt + PVBatt;
        Discharge = BattLoad;

        PurchaseCost = price * GridTotal;
        BatteryWorkCost = 0.005 * (GridBatt + PVBatt + BattLoad);
        HourCost = PurchaseCost + BatteryWorkCost;

        /*
           Sprawdzenie czy w rozwiązaniu wystąpiły godziny z jednoczesnym ładowaniem i rozładowaniem magazynu.
        */
        if Charge > 0.0001 and Discharge > 0.0001 then Simultaneous = 1;
        else Simultaneous = 0;

        format demand pv price GridLoad GridBatt PVLoad PVBatt BattLoad
               SOC UnusedPV GridTotal PVUsed Charge Discharge
               PurchaseCost BatteryWorkCost HourCost 12.2;
    run;


    /* 
       Podsumowanie 
       */

    proc sql;
        create table work.summary_&scen as
        select
            "&scen" as Scenario length=32,

            sum(HourCost) as TotalCost format=12.2,
            sum(PurchaseCost) as PurchaseCost format=12.2,
            sum(BatteryWorkCost) as BatteryWorkCost format=12.2,

            sum(GridTotal) as EnergyFromGrid format=12.2,
            sum(PVUsed) as PVUsed format=12.2,
            sum(UnusedPV) as UnusedPV format=12.2,

            sum(Charge) as BatteryCharged format=12.2,
            sum(Discharge) as BatteryDischarged format=12.2,

            min(SOC) as MinSOC format=12.2,
            max(SOC) as MaxSOC format=12.2,

            max(GridTotal) as MaxGridHour format=12.2,
            sum(Simultaneous) as SimultaneousHours
        from work.solution_&scen;
    quit;

%mend solve_energy;


/* 
   Uruchomienie modelu dla scenariuszy
   */

/* Scenariusz bazowy */
%solve_energy(
    scen=base,
    pv_factor=1,
    peak_factor=1,
    bmax=220
);

/* Scenariusz 2:
   wzrost cen energii w godzinach szczytowych o 25% */
%solve_energy(
    scen=highprice,
    pv_factor=1,
    peak_factor=1.25,
    bmax=220
);

/* Scenariusz 3:
   pochmurny dzień, czyli produkcja PV niższa o 40% */
%solve_energy(
    scen=cloudy,
    pv_factor=0.60,
    peak_factor=1,
    bmax=220
);


/* 
   4. Zestawienie wyników wszystkich scenariuszy
    */

data work.all_summaries;
    set work.summary_base
        work.summary_highprice
        work.summary_cloudy;
run;

title "Porownanie scenariuszy - podsumowanie wynikow";
proc print data=work.all_summaries noobs label;
    label
        Scenario = "Scenariusz"
        TotalCost = "Koszt calkowity"
        PurchaseCost = "Koszt zakupu energii"
        BatteryWorkCost = "Koszt pracy magazynu"
        EnergyFromGrid = "Energia kupiona z sieci"
        PVUsed = "Wykorzystana energia PV"
        UnusedPV = "Niewykorzystana energia PV"
        BatteryCharged = "Energia wprowadzona do magazynu"
        BatteryDischarged = "Energia pobrana z magazynu"
        MinSOC = "Minimalny stan magazynu"
        MaxSOC = "Maksymalny stan magazynu"
        MaxGridHour = "Maksymalny godzinowy pobor z sieci"
        SimultaneousHours = "Liczba godzin jednoczesnego ladowania i rozladowania";
run;
title;


/* Połączenie rozwiązań godzinowych */
data work.all_solutions;
    set work.solution_base
        work.solution_highprice
        work.solution_cloudy;
run;


/* 
   Dodatkowa analiza wyników dla scenariusza bazowego
 */

/* Pełne rozwiązanie godzinowe */
title "Scenariusz bazowy - rozwiazanie godzinowe";
proc print data=work.solution_base noobs;
    var hour demand pv price
        GridLoad GridBatt PVLoad PVBatt BattLoad SOC UnusedPV
        GridTotal Charge Discharge HourCost Simultaneous;
run;
title;


/* Godziny z najwyższym poborem energii z sieci */
proc sort data=work.solution_base out=work.top_grid_base;
    by descending GridTotal;
run;

title "Scenariusz bazowy - 5 godzin z najwyzszym poborem energii z sieci";
proc print data=work.top_grid_base(obs=5) noobs;
    var hour demand pv price GridLoad GridBatt GridTotal SOC HourCost;
run;
title;


/* Godziny aktywnej pracy magazynu */
data work.battery_activity_base;
    set work.solution_base;
    if Charge > 0.0001 or Discharge > 0.0001;
run;

title "Scenariusz bazowy - godziny aktywnej pracy magazynu";
proc print data=work.battery_activity_base noobs;
    var hour price GridBatt PVBatt Charge BattLoad Discharge SOC;
run;
title;


/* Godziny z niewykorzystana energia PV */
data work.unused_pv_base;
    set work.solution_base;
    if UnusedPV > 0.0001;
run;

title "Scenariusz bazowy - godziny z niewykorzystana energia PV";
proc print data=work.unused_pv_base noobs;
    var hour demand pv PVLoad PVBatt UnusedPV SOC;
run;
title;


/* Sprawdzenie jednoczesnego ładowania i rozładowywania */
data work.simultaneous_base;
    set work.solution_base;
    if Simultaneous = 1;
run;

title "Kontrola: godziny jednoczesnego ladowania i rozladowywania magazynu";
proc print data=work.simultaneous_base noobs;
    var hour GridBatt PVBatt Charge BattLoad Discharge SOC HourCost;
run;
title;


/* 
   Wykresy 
    */

/* Pokrycie zapotrzebowania kampusu */
title "Scenariusz bazowy: zrodla pokrycia zapotrzebowania kampusu";
proc sgplot data=work.solution_base;
    series x=hour y=GridLoad / markers legendlabel="Siec -> kampus";
    series x=hour y=PVLoad / markers legendlabel="PV -> kampus";
    series x=hour y=BattLoad / markers legendlabel="Magazyn -> kampus";
    xaxis integer label="Godzina";
    yaxis label="Energia [kWh]";
run;
title;


/* Stan magazynu energii */
title "Scenariusz bazowy: stan magazynu energii";
proc sgplot data=work.solution_base;
    series x=hour y=SOC / markers legendlabel="Stan magazynu";
    refline 20 220 / axis=y lineattrs=(pattern=shortdash);
    xaxis integer label="Godzina";
    yaxis label="Stan magazynu [kWh]";
run;
title;


/* Ładowanie i rozładowywanie magazynu */
title "Scenariusz bazowy - ladowanie i rozladowywanie magazynu";
proc sgplot data=work.solution_base;
    series x=hour y=Charge / markers legendlabel="Ladowanie magazynu";
    series x=hour y=Discharge / markers legendlabel="Rozladowanie magazynu";
    xaxis integer label="Godzina";
    yaxis label="Energia [kWh]";
run;
title;


/* Porównanie kosztów całkowitych scenariuszy */
title "Porownanie kosztu calkowitego w scenariuszach";
proc sgplot data=work.all_summaries;
    vbar Scenario / response=TotalCost datalabel;
    xaxis label="Scenariusz";
    yaxis label="Koszt calkowity";
run;
title;


/* Porównanie energii kupionej z sieci */
title "Porownanie ilosci energii kupionej z sieci";
proc sgplot data=work.all_summaries;
    vbar Scenario / response=EnergyFromGrid datalabel;
    xaxis label="Scenariusz";
    yaxis label="Energia kupiona z sieci [kWh]";
run;
title;
