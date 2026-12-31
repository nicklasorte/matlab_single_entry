function folder = server_status_rev3(app, tf_server_status, opts)
%SERVER_STATUS_REV3 Write this server's heartbeat file, without cd and without waiting forever.
%   folder = SERVER_STATUS_REV3(app, tf_server_status) does what Nick's
%   server_status_rev2 (matlab_single_entry/lib) does: in a compiled app
%   (isdeployed) with tf_server_status = 1, it saves computer_name to
%   Z:\MATLAB\Server_Status\<COMPUTERNAME>.mat, so the file's date shows the
%   server is alive. The folder stays Z:\MATLAB\Server_Status (Nick,
%   2026-12-19). It returns the folder it uses.
%
%   Changes from rev2:
%     - No cd: it saves by full path. rev2 cd'd to Z:, saved, and cd'd back,
%       each in a while loop with no exit, so a server that lost its Z:
%       drive hung there forever, and an error between the two cds left the
%       run in the wrong folder.
%     - At most `tries` attempts, 0.1 s apart (default 50, about 5 s); then
%       a message and return, never an error: the heartbeat is advisory and
%       must not stop a simulation.
%     - The file is written to a temporary name and moved into place
%       (java.nio.file.Files.move, ATOMIC_MOVE), so a reader never sees a
%       half-written file.
%     - The computer name falls back to HOSTNAME, then Java's host name,
%       where COMPUTERNAME isn't set (not Windows).
%
%   Name-value options: status_folder (default Z:\MATLAB\Server_Status),
%   tries (default 50), force (true writes even when not deployed; for tests).
%
%   Built-ins: isdeployed, getenv, save, java.nio.file.Files.move.

arguments
    app
    tf_server_status (1, 1) double
    opts.status_folder (1, 1) string = "Z:\MATLAB\Server_Status"
    opts.tries (1, 1) double {mustBePositive, mustBeInteger} = 50
    opts.force (1, 1) logical = false
end
folder = opts.status_folder;
if tf_server_status ~= 1 || ~(isdeployed || opts.force)
    return
end
computer_name = getenv("COMPUTERNAME");
if isempty(computer_name)
    computer_name = getenv("HOSTNAME");
end
if isempty(computer_name)
    computer_name = char(java.net.InetAddress.getLocalHost().getHostName());
end
file = fullfile(folder, string(computer_name) + ".mat");
tmp = fullfile(folder, ".tmp_" + string(java.util.UUID.randomUUID()) + ".mat");
for attempt = 1:opts.tries
    try
        save(tmp, "computer_name");
        java.nio.file.Files.move(java.io.File(char(tmp)).toPath(), java.io.File(char(file)).toPath(), ...
            [java.nio.file.StandardCopyOption.REPLACE_EXISTING, java.nio.file.StandardCopyOption.ATOMIC_MOVE]);
        return
    catch
        if isfile(tmp)
            try
                delete(tmp);            % best-effort cleanup
            catch
            end
        end
        pause(0.1)
    end
end
message(app, "Server status: couldn't write " + file + " after " + opts.tries + " tries; continuing.");
end

function message(app, msg)
% Show a message in the app, or in the Command Window
if exist("disp_progress", "file") == 2
    disp_progress(app, char(msg));
else
    disp(msg);
end
end
