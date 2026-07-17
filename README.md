# Campus Energy Cost Optimization with Photovoltaics and Battery Storage

## Overview

This repository contains a linear programming model developed in SAS to optimize the hourly energy supply schedule of a university campus.

The model minimizes the total cost of supplying electricity while accounting for:

- electricity purchased from the power grid,
- photovoltaic energy generation,
- direct use of photovoltaic energy,
- battery charging and discharging,
- battery capacity and power limits,
- charging and discharging efficiency,
- hourly electricity prices,
- technical battery operating costs.

The optimization problem was implemented using `PROC OPTMODEL` in SAS and solved over a 24-hour planning horizon.

## Authors

- Zuzanna Zaręba
- Filip Bednorz

## Project Objective

The objective of the model is to determine the least-cost hourly energy supply schedule for a university campus.

For every hour, the model decides:

- how much electricity should be purchased from the grid and used directly,
- how much grid electricity should be used to charge the battery,
- how much photovoltaic energy should be used directly,
- how much photovoltaic energy should be stored,
- how much energy should be discharged from the battery,
- what the battery state of charge should be,
- how much photovoltaic energy, if any, remains unused.

The model must satisfy the campus electricity demand in every hour while respecting all technical battery constraints.

## Technologies and Methods

- SAS
- SAS Studio
- `PROC OPTMODEL`
- Linear programming
- Mathematical optimization
- Operations research
- Scenario analysis
- Data visualization with `PROC SGPLOT`

## Input Data

The model uses hourly input data for a single 24-hour period:

- campus electricity demand in kWh,
- photovoltaic generation in kWh,
- grid electricity price in PLN/kWh.

The input values are illustrative project data created to demonstrate the optimization model.

The complete dataset is embedded directly in the SAS program. No external dataset is required to run the project.

## Model Formulation

### Planning Horizon

The planning horizon consists of 24 hourly periods:

```text
T = {1, 2, ..., 24}
```

### Main Parameters

| Parameter | Description |
|---|---|
| `D[t]` | Campus electricity demand in hour `t` |
| `PV[t]` | Available photovoltaic energy in hour `t` |
| `c[t]` | Grid electricity price in hour `t` |
| `B0` | Initial battery state of charge |
| `Bmin` | Minimum battery state of charge |
| `Bmax` | Maximum battery capacity |
| `Bend` | Required minimum final battery state |
| `Cmax` | Maximum hourly battery charging amount |
| `Rmax` | Maximum hourly battery discharging amount |
| `eta_c` | Battery charging efficiency |
| `eta_d` | Battery discharging efficiency |
| `alpha` | Technical battery operating cost |

### Decision Variables

| SAS variable | Description |
|---|---|
| `g[t]` | Grid energy used directly by the campus |
| `h[t]` | Grid energy used to charge the battery |
| `p[t]` | Photovoltaic energy used directly by the campus |
| `q[t]` | Photovoltaic energy used to charge the battery |
| `r[t]` | Battery energy used by the campus |
| `s[t]` | Battery state of charge at the end of hour `t` |
| `u[t]` | Unused photovoltaic energy |

All decision variables are continuous and non-negative.

### Objective Function

The objective is to minimize the sum of grid electricity purchase costs and the technical cost of battery operation:

```text
min Z =
    sum over t of c[t] × (g[t] + h[t])
    +
    alpha × sum over t of (h[t] + q[t] + r[t])
```

The first part represents the cost of all electricity purchased from the grid.

The second part represents a simplified technical operating cost associated with charging and discharging the battery.

### Main Constraints

#### 1. Campus Demand Balance

Electricity demand must be fully covered by grid electricity, photovoltaic energy or battery discharge:

```text
g[t] + p[t] + r[t] = D[t]
```

#### 2. Photovoltaic Energy Balance

Available photovoltaic energy can be used directly, stored in the battery or remain unused:

```text
p[t] + q[t] + u[t] = PV[t]
```

#### 3. Battery Balance in the First Hour

The battery state in the first hour depends on its initial state, charging efficiency, and discharged energy:

```text
s[1] = B0 + eta_c × (h[1] + q[1]) - r[1] / eta_d
```

#### 4. Battery Balance in Subsequent Hours

For hours 2 to 24, the battery state depends on the previous hour:

```text
s[t] = s[t-1] + eta_c × (h[t] + q[t]) - r[t] / eta_d
```

#### 5. Battery Capacity Limits

The battery state of charge must remain within the allowed technical range:

```text
Bmin <= s[t] <= Bmax
```

#### 6. Charging Limit

The total amount of energy directed to the battery in one hour cannot exceed the maximum charging limit:

```text
h[t] + q[t] <= Cmax
```

#### 7. Discharging Limit

The amount of energy discharged from the battery in one hour cannot exceed the maximum discharging limit:

```text
r[t] <= Rmax
```

#### 8. Final Battery State Requirement

The battery must retain the required minimum amount of energy at the end of the planning horizon:

```text
s[24] >= Bend
```

## Scenario Analysis

The model is evaluated under three scenarios.

### Base Scenario

The base scenario represents standard operating conditions:

- standard photovoltaic generation,
- standard hourly electricity prices,
- battery capacity of 220 kWh.

### High-Price Scenario

The high-price scenario examines the effect of increased electricity prices during peak hours:

- photovoltaic generation remains unchanged,
- electricity prices in selected peak hours are increased by 25%,
- peak periods include hours 7–9 and 17–20,
- battery capacity remains equal to 220 kWh.

### Cloudy-Day Scenario

The cloudy-day scenario examines the effect of reduced photovoltaic production:

- photovoltaic generation is reduced by 40%,
- electricity prices remain unchanged,
- battery capacity remains equal to 220 kWh.

## Results

| Scenario | Total cost [PLN] | Grid energy purchased [kWh] | PV energy used [kWh] | Unused PV [kWh] |
|---|---:|---:|---:|---:|
| Base | 1813.15 | 2488.02 | 930.00 | 0.00 |
| High price | 2014.94 | 2491.00 | 930.00 | 0.00 |
| Cloudy day | 2095.95 | 2860.02 | 558.00 | 0.00 |

The base formulation contains:

- 168 decision variables,
- 169 constraints,
- a linear objective function,
- an optimal solution status.

## Key Findings

- The minimum total cost in the base scenario is **1813.15 PLN**.
- The total campus electricity demand during the analysed day is **3401 kWh**.
- In the base scenario, **2488.02 kWh** of electricity is purchased from the grid.
- In the base scenario, **930 kWh** of photovoltaic energy is used.
- All available photovoltaic energy is used in every analysed scenario.
- No photovoltaic energy remains unused.
- The battery shifts energy from lower-cost or high-production periods to hours with higher electricity prices.
- In the base scenario, approximately **369.47 kWh** is directed to the battery.
- Approximately **352.45 kWh** is discharged from the battery.
- The battery state of charge remains between **20 kWh** and **220 kWh**.
- The final battery state in the base scenario is **60 kWh**.
- The highest grid electricity purchases occur during evening hours, when photovoltaic production is low or unavailable.
- The high-price scenario increases the total cost by approximately **11.1%** compared with the base scenario.
- The cloudy-day scenario increases the total cost by approximately **15.6%** compared with the base scenario.
- Reduced photovoltaic generation has a greater cost impact than the analysed increase in peak electricity prices.
- No simultaneous battery charging and discharging occurred in the obtained solutions.

## Interpretation

The results show that photovoltaic generation is the main factor reducing the amount of electricity purchased from the grid.

Battery storage improves system flexibility by shifting energy between different hours. The battery is charged during periods of lower electricity prices or higher photovoltaic availability and discharged during periods of higher electricity prices and increased demand.

In the high-price scenario, the total cost increases mainly because electricity becomes more expensive during peak hours. The amount of electricity purchased from the grid remains close to the value observed in the base scenario.

In the cloudy-day scenario, lower photovoltaic generation must be replaced with additional electricity purchased from the grid. This leads to the highest total cost among the analysed scenarios.

The analysis indicates that reduced photovoltaic availability represents a greater cost risk than the analysed increase in peak electricity prices.

## Model Outputs

The SAS program produces:

- a summary of input data,
- an hourly optimization solution for every scenario,
- total cost summaries,
- electricity purchase summaries,
- photovoltaic energy utilization summaries,
- battery charging and discharging results,
- battery state-of-charge results,
- the five hours with the highest grid electricity consumption,
- hours of active battery operation,
- a check for unused photovoltaic energy,
- a check for simultaneous charging and discharging,
- charts showing the campus energy supply structure,
- a battery state-of-charge chart,
- a battery charging and discharging chart,
- scenario cost comparisons,
- grid electricity purchase comparisons.

## How to Run the Project

1. Open SAS Studio or another SAS environment with access to `PROC OPTMODEL`.
2. Open the following file:

   ```text
   src/campus_energy_cost_optimization.sas
   ```

3. Run the complete SAS program.
4. Review the generated optimization tables and charts.
5. Modify the scenario parameters to perform additional analyses.

## Creating a Custom Scenario

The model can be executed through the `solve_energy` macro.

A new scenario can be created by specifying:

- `scen` – scenario name,
- `pv_factor` – photovoltaic generation multiplier,
- `peak_factor` – peak-hour electricity price multiplier,
- `bmax` – maximum battery capacity.

Example:

```sas
%solve_energy(
    scen=custom,
    pv_factor=0.80,
    peak_factor=1.15,
    bmax=180
);
```

This example represents:

- a 20% reduction in photovoltaic generation,
- a 15% increase in peak-hour electricity prices,
- a battery capacity of 180 kWh.
