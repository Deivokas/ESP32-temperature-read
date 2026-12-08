clear; clc; close all;

load('raw_data.mat');
x = x(:);
N = length(x);
t = (0:N-1)' * Ts / 60;
fprintf('Loaded %d samples, Ts = %g s, Fs = %g Hz\n\n', N, Ts, Fs);

%% ============ PARAMETERS ============

alpha  = [0.1 0.2 0.4 1 -0.2 2 2.2 -1];
alpha_stable   = find(abs(1 - alpha) <  1);
alpha_unstable = find(abs(1 - alpha) >= 1);

colors = lines(length(alpha));
gray = [0.6 0.6 0.6];

%% ============ FILTER ============

Y = zeros(N, length(alpha));
for k = 1:length(alpha)
    b  = alpha(k);                 % numerator coefficients
    a  = [1 -(1-alpha(k))];        % denominator coefficients
    zi = (1-alpha(k))*x(1);        % initial state, y[-1] = x[0]
    Y(:,k) = filter(b, a, x, zi);  % y[n] = alpha*x[n] + (1-alpha)*y[n-1]
end

%% ============ STABLE FILTERS ============

figure;
subplot(2,1,1);
plot(t, x, 'Color', gray, 'LineWidth', 1.5);
grid on; xlabel('Time [min]'); ylabel('Temperature [°C]');
title('Raw data');

subplot(2,1,2);
for k = alpha_stable
    plot(t, Y(:,k), 'Color', colors(k,:), 'LineWidth', 1.4); hold on;
end
grid on; xlabel('Time [min]'); ylabel('Temperature [°C]');
title('Filtered');
legend('\alpha = 0.1', '\alpha = 0.2', '\alpha = 0.4', '\alpha = 1');

%% ============ UNSTABLE FILTERS ============

figure;
for j = 1:length(alpha_unstable)
    k = alpha_unstable(j);
    subplot(4,1,j);
    stairs(t, x, 'Color', gray, 'LineWidth', 1.5); hold on;
    plot(t, Y(:,k), 'Color', colors(k,:), 'LineWidth', 1.4);
    ylim([min(x) - 0.5, max(x) + 0.5]);
    grid on; ylabel('°C');
    title(sprintf('\\alpha = %g   (pole z = %g)', alpha(k), 1-alpha(k)));
    legend('Raw', 'Filtered');
end
xlabel('Time [min]');

%% ============ STABLE SEPARATE ALPHAS ============

figure;
for j = 1:length(alpha_stable)
    k = alpha_stable(j);
    subplot(4,1,j);
    plot(t, x, 'Color', gray, 'LineWidth', 1.5); hold on;
    plot(t, Y(:,k), 'Color', colors(k,:), 'LineWidth', 1.4);
    grid on; ylabel('°C');
    title(sprintf('\\alpha = %g   (pole z = %g)', alpha(k), 1-alpha(k)));
    legend('Raw', 'Filtered');
end
xlabel('Time [min]');

%% ============ POLE-ZERO ============

figure;
for j = 1:length(alpha_stable)
    k = alpha_stable(j);
    subplot(2,4,j);
    zplane(alpha(k), [1 -(1-alpha(k))]); grid on;
    title(sprintf('\\alpha = %g: zero 0, pole %g', alpha(k), 1-alpha(k)));
end

for j = 1:length(alpha_unstable)
    k = alpha_unstable(j);
    subplot(2,4,4+j);
    zplane(alpha(k), [1 -(1-alpha(k))]); grid on;
    title(sprintf('\\alpha = %g: zero 0, pole %g', alpha(k), 1-alpha(k)));
end

%% ============ IMPULSE AND FREQUENCY RESPONSE (STABLE) ============

L    = 25;
tL   = (0:L-1) * Ts;

figure;
subplot(2,1,1);
for k = alpha_stable
    h = impz(alpha(k), [1 -(1-alpha(k))], L);
    stem(tL, h, 'filled', 'Color', colors(k,:), 'MarkerSize', 4); hold on;
end
grid on; xlabel('t, s'); ylabel('h[n]');
title('Impulse response h[n] = \alpha(1-\alpha)^n');
legend('\alpha = 0.1', '\alpha = 0.2', '\alpha = 0.4', '\alpha = 1');

subplot(2,1,2);
for k = alpha_stable
    [H, f] = freqz(alpha(k), [1 -(1-alpha(k))], 1024, Fs);
    plot(f*1000, 20*log10(abs(H)), 'Color', colors(k,:), 'LineWidth', 1.4); hold on;
end
grid on; xlabel('Frequency [mHz]'); ylabel('|H| [dB]');
title('Frequency response');
legend('\alpha = 0.1', '\alpha = 0.2', '\alpha = 0.4', '\alpha = 1', 'Location', 'southwest');

%% ============ IMPULSE RESPONSE (LINEAR AND LOGARITHMIC FOR UNSTABLE) ============

figure;
for j = 1:length(alpha_unstable)
    k = alpha_unstable(j);
    subplot(2,4,j);
    h = impz(alpha(k), [1 -(1-alpha(k))], L);
    stem(tL, h, 'filled', 'Color', colors(k,:), 'MarkerSize', 4);
    grid on; xlabel('Time [s]'); ylabel('h[n]');
    title(sprintf('Impulse response, \\alpha = %g', alpha(k)));
end

subplot(2,1,2);
for k = alpha_unstable
    h = impz(alpha(k), [1 -(1-alpha(k))], L);
    semilogy(tL, abs(h), 'o-', 'Color', colors(k,:), 'LineWidth', 1.4, ...
             'MarkerFaceColor', colors(k,:), 'MarkerSize', 4); hold on;
end
grid on; xlabel('Time [s]'); ylabel('|h[n]| (log scale)');
title('Impulse response (log scale)');
legend('\alpha = -0.2', '\alpha = 2', '\alpha = 2.2', '\alpha = -1', 'Location', 'northwest');