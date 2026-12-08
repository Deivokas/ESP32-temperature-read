clear; clc; close all;

%% ============ SETTINGS ============
PORT        = 5005;
N_TARGET    = 900;       
Ts          = 2;          
Fs          = 1/Ts;       
TIMEOUT_MS  = 10000;      
MAX_TIMEOUTS = 30;        
OUT_FILE    = 'raw_data.mat';
SAVE_EVERY  = 30;         

%% ============ UDP SOCKET (OPENING) ============

SOCK_KEY = 'DHT22_UDP_SOCKET';
oldSock = getappdata(0, SOCK_KEY);
if ~isempty(oldSock)
    try
        if ~oldSock.isClosed()
            oldSock.close();
            fprintf('Closed UDP socket left open by a previous run.\n');
        end
    catch
    end
    rmappdata(0, SOCK_KEY);
end

try
    sock = java.net.DatagramSocket(PORT);
catch err
    java.lang.System.gc();          
    pause(1);
    try
        sock = java.net.DatagramSocket(PORT);
    catch
        error(['UDP port %d is still in use.\n' ...
               'Check in a terminal who holds it:   ss -ulpn ''sport = :%d''\n' ...
               'If it is MATLAB (a socket from an earlier test that was cleared ' ...
               'without close()), restart MATLAB once; this script then closes ' ...
               'its own sockets automatically.\n(%s)'], PORT, PORT, char(err.message));
    end
end
setappdata(0, SOCK_KEY, sock);
sock.setSoTimeout(TIMEOUT_MS);
cleanupObj = onCleanup(@() closeSocket(sock));  

buf    = zeros(1, 64, 'int8');
packet = java.net.DatagramPacket(buf, numel(buf));

fprintf('Listening on UDP port %d. Target: %d samples (~%.1f min).\n', ...
        PORT, N_TARGET, N_TARGET*Ts/60);

%% ============ LIVE PLOT ============
fig = figure('Name', 'Live DHT22 temperature');
hLine = plot(NaN, NaN, '.-');
grid on; xlabel('Time [min]'); ylabel('Temperature [°C]');
title('Recording...');

%% ============ LOOP ============
x    = nan(N_TARGET, 1);
t_rx = nan(N_TARGET, 1);
n    = 0;
nTimeouts = 0;
tStart = [];

while n < N_TARGET
    try
        sock.receive(packet);
    catch err
        if contains(char(err.message), 'SocketTimeoutException') || ...
           contains(char(err.message), 'timed out')
            nTimeouts = nTimeouts + 1;
            fprintf('  ...no packet for %d s (timeout %d/%d)\n', ...
                    TIMEOUT_MS/1000, nTimeouts, MAX_TIMEOUTS);
            if nTimeouts >= MAX_TIMEOUTS
                warning('Too many timeouts, stopping recording.');
                break;
            end
            continue;
        else
            rethrow(err);
        end
    end
    nTimeouts = 0;

    data = packet.getData();
    len  = packet.getLength();
    msg  = strtrim(char(data(1:len)'));
    val  = str2double(msg);

    if isnan(val) || val < -40 || val > 80     
        fprintf('  Ignored invalid packet: "%s"\n', msg);
        continue;
    end

    if isempty(tStart)
        tStart = tic;
        t0 = datetime('now');
        fprintf('First packet from %s\n', char(packet.getAddress().getHostAddress()));
    end

    n = n + 1;
    x(n) = val;
    t_rx(n) = toc(tStart);

    fprintf('%4d / %d   t = %7.1f s   T = %.2f °C\n', n, N_TARGET, t_rx(n), val);

    if isvalid(fig)
        set(hLine, 'XData', t_rx(1:n)/60, 'YData', x(1:n));
        drawnow limitrate;
    end

    if mod(n, SAVE_EVERY) == 0
        saveData(OUT_FILE, x(1:n), t_rx(1:n), Ts, Fs, t0);
    end
end

%% ============ SAVE ============
x    = x(1:n);
t_rx = t_rx(1:n);
if n == 0
    error('No samples received. Check WiFi, IP address and firewall (sudo ufw allow 5005/udp).');
end
saveData(OUT_FILE, x, t_rx, Ts, Fs, t0);
fprintf('\nSaved %d samples to %s\n', n, OUT_FILE);

%% ============ CHECK ============
dt = diff(t_rx);
nGaps = sum(dt > 1.5*Ts);
fprintf('Mean interval: %.3f s, max interval: %.2f s, gaps > %.1f s: %d\n', ...
        mean(dt), max(dt), 1.5*Ts, nGaps);
if isvalid(fig), title(sprintf('Recorded %d samples', n)); end

%% ============ UDP SOCKET (CLOSING) ============
clear cleanupObj;   % closes the socket
function saveData(fname, x, t_rx, Ts, Fs, t0) %#ok<INUSD>
    save(fname, 'x', 't_rx', 'Ts', 'Fs', 't0');
end

function closeSocket(sock)
    if ~isempty(sock) && ~sock.isClosed()
        sock.close();
        fprintf('UDP socket closed.\n');
    end
    if isappdata(0, 'DHT22_UDP_SOCKET')
        rmappdata(0, 'DHT22_UDP_SOCKET');
    end
end