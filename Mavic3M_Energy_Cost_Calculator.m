%%DJI Mavic 3M Energy and Cost Calculations

%%User Inputs
fprintf('\nCOMPONENT COUNT\n')
drone_count = askValue('Number of DJI Mavic 3M drones');
battery_count = askValue('Total batteries available per drone (including the installed battery)');
battery_uses = askValue('Full-battery-equivalent uses per drone per day (1.0 = 77 Wh used per drone per day)');

fprintf('\nSOLAR AND STORAGE INPUTS\n');
max_sun = askValue('Peak sun hours per day');
pvarray_count = askValue('Number of 1-kW PV arrays for the all configurations');
storage_count = askValue('Number of 3-kWh storage units for all configurations');

fprintf('\nELECTRICITY COST INPUTS\n');
electricity_rate = askValue('Electricity cost per kWh');
operating_days = askValue('Operating days per year');

fprintf('\nLAND AREA AND PLACEMENTS\n');
farm_x = askValue('Total horizontal width of land in meters');
farm_y = askValue('Total vertical length of land in meters');

seed_x = zeros(drone_count, 1); %drone_count x 1 array filled entirely with zeros
seed_y = zeros(drone_count, 1);
for i = 1:drone_count
    fprintf('\nEnter coordinates for drone configuration %d\n', i);
    seed_x(i) = askValue(sprintf('X coordinate for drone configuration %d', i));
    seed_y(i) = askValue(sprintf('Y coordinate for drone configuration %d', i));
end



%%Energy Calculations
batterycapacity_Wh = 77; %Watt-hours of standard DJI Mavic 3M battery
pv_energyrate = 0.86; %average percentage of solar panel's energy output that is actually generated
charge_efficiency = 0.90; %average energy supplied by charging system that makes it to battery
max_flight = 43; %maximum dji mavic 3m flight time in minutes

total_batteries = drone_count * battery_count;
totalbatterycapacity_Wh = total_batteries * batterycapacity_Wh;
totalbatterycapacity_kWh = totalbatterycapacity_Wh / 1000;

%Approximate Battery-side Energy Consumed by Daily Usage
dailybatterycapacity_Wh = drone_count * battery_uses * batterycapacity_Wh;
chargeloss_Wh = dailybatterycapacity_Wh / charge_efficiency;

%PV Estimate For Full Set of Charging Configurations
solarcapacity_watts = pvarray_count * 1000; %each array is 1000 Watts (1 kW)
dailysolar_Wh = solarcapacity_watts * max_sun * pv_energyrate;
dailysolar_KWh = dailysolar_Wh / 1000; %kilo conversion

%Stationary Storage
storage_Wh = storage_count * 3000;
storage_KWh = storage_Wh / 1000;

if chargeloss_Wh > 0
    percent_coverage = 100 * min(dailysolar_Wh, chargeloss_Wh) / chargeloss_Wh; %solar coverage percentage
else
    percent_coverage = 100;
end

solar_leftover = max(0, dailysolar_Wh - chargeloss_Wh); %leftover solar energy after charging requirement is met
solar_shortcomings = max(0, chargeloss_Wh - dailysolar_Wh); %amount of solar energy needed when generation isn't able to meet charging requirement
flightpower_dissipation_W = 77 / (max_flight / 60);
totalflightpower_W = drone_count * flightpower_dissipation_W;



%%Cost Calculations

%below are standard approximate costs
drone_cost = 5100;
sparebatt_cost = 159;
pvarray_cost = 1000;
storage_cost = 1700;

spare_batts = drone_count * max(battery_count - 1, 0);
totaldrone_cost = drone_count * drone_cost;
totalsparebatt_cost = spare_batts * sparebatt_cost;
totalpv_cost = pvarray_count * pvarray_cost;
totalstorage_cost = storage_count * storage_cost;
total_cost = totaldrone_cost + totalsparebatt_cost + totalpv_cost + totalstorage_cost;

%%Power Grid Energy Calculations (solar energy goes through storage, one usable charge per day
baseline = chargeloss_Wh; 
storage_efficiency = 0.90;
storage_frac = 0.80;
usedstorage_Wh = storage_Wh * storage_frac; 
leftoversolar_Wh = min((dailysolar_Wh * storage_efficiency), usedstorage_Wh);
usedsolar_Wh = min(chargeloss_Wh, leftoversolar_Wh);
solargrid = max(0, (chargeloss_Wh - usedsolar_Wh));
solarcoverage = (usedsolar_Wh / baseline) * 100;
baseline_cost = (baseline / 1000) * electricity_rate;
solargrid_cost = (solargrid / 1000) * electricity_rate;
savings = (baseline_cost - solargrid_cost) * operating_days;



%%Input
function value = askValue(promptText)
    prompt = sprintf('%s ', promptText);
    value = input(prompt);
end


%%Area + Surveillance Calculations + Plot Generation
figure;
hold on;
boundarydist = zeros(drone_count, 1); %distance to farm "wall"
dronedist = zeros(drone_count, 1); %distance to nearest separate drone configuration
voronoirad = zeros(drone_count, 1); %surveillance radius
voronoiarea = zeros(drone_count, 1); %surveillance area
theta = linspace(0, 2 * pi, 200);
opradius = 15000; %15 km operational radius for dji mavic 3m


if drone_count >= 2
    [vx, vy] = voronoi(seed_x, seed_y);
    plot(vx, vy, 'k:', 'LineWidth', 1.5);
end



for i = 1:drone_count
    boundarydist(i) = min([seed_x(i), farm_x - seed_x(i), seed_y(i), farm_y - seed_y(i)]); 
    dists = hypot(seed_x - seed_x(i), seed_y -seed_y(i)); %square root of sum of squares to determine distance from one configuration to all others
    dists(i) = Inf; %way to ignore distance from itself to itself
    dronedist(i) = min(dists);
    voronoirad(i) = min(boundarydist(i), dronedist(i) / 2); %max non-overlapping radius
    voronoiarea(i) = pi * voronoirad(i) ^ 2;
end

for i = 1:drone_count
    circlex = seed_x(i) + voronoirad(i) * cos(theta);
    circley = seed_y(i) + voronoirad(i) * sin(theta);
    plot(circlex, circley, 'g-', 'LineWidth', 2);
end

rectangle('Position', [0, 0, farm_x, farm_y], 'EdgeColor', 'k', 'LineWidth', 2);
plot(seed_x, seed_y, 'ro', 'MarkerFaceColor', 'r', 'MarkerSize', 8);
for i = 1:drone_count
    text(seed_x(i), seed_y(i), sprintf(' Station %d', i));
end
axis equal;
xlim([0 farm_x]);
ylim([0 farm_y]);
xlabel('Farm width (meters)');
ylabel('Farm length (meters)');
title('Drone Charging Station Configurations and Surveillance Area Visualization');
grid on;
hold off;

%%Cost Comparison
cost_without_solar = totaldrone_cost + totalsparebatt_cost; %initial
cost_with_solar = cost_without_solar + totalpv_cost + totalstorage_cost; %inital with solar
dailycost_base = (chargeloss_Wh / 1000) * electricity_rate;
dailycost_pv = (solargrid / 1000) * electricity_rate;
solar_infrastructure_cost = totalpv_cost + totalstorage_cost;
payback_years = solar_infrastructure_cost / savings;

%%Dsplay Solar vs Grid Results
fprintf('\nENERGY CONSUMPTION\n');
fprintf('Daily grid energy WITHOUT solar: %.2f kWh\n', dailycost_base);
fprintf('Daily grid energy WITH solar: %.2f kWh\n', dailycost_pv);
fprintf('Daily solar energy used: %.2f kWh\n', usedsolar_Wh / 1000);
fprintf('Solar coverage: %.2f%%\n', solarcoverage);
fprintf('\nELECTRICITY COST\n');
fprintf('Daily cost WITHOUT solar: $%.2f\n', cost_without_solar);
fprintf('Daily cost WITH solar: $%.2f\n', cost_with_solar);
fprintf('Annual electricity savings: $%.2f\n', savings);
fprintf('\nINITIAL INFRASTRUCTURE COST\n');
fprintf('Cost WITHOUT solar: $%.2f\n', cost_without_solar);
fprintf('Cost WITH solar: $%.2f\n', cost_with_solar);
fprintf('Additional solar investment: $%.2f\n', solar_infrastructure_cost);
fprintf('Simple payback period: %.2f years\n', payback_years);