function h = p2p_folder_waitbar_rev1(action, varargin)
%P2P_FOLDER_WAITBAR_REV1 One waitbar for a whole part, ticked after each folder.
%   h = P2P_FOLDER_WAITBAR_REV1("start", title, num_folders) opens the bar.
%   P2P_FOLDER_WAITBAR_REV1("tick", h, num_failed) counts one more folder
%   and shows the count, the failures, the elapsed time, and an estimate of
%   the time left.
%   P2P_FOLDER_WAITBAR_REV1("close", h) closes it.
%
%   The bar can't stop a run: with no display, h is [] and the other calls
%   do nothing; the same holds after someone closes the bar.
%   The estimate is elapsed time per folder times the folders left. On a
%   restart it counts folders that were already finished, which take almost
%   no time; the folder order is random, so they're spread over the run.
%
%   Built-ins: waitbar. Considered ParForWaitbarCreateMH_time (lib), which
%   rev14 used: it needs a DataQueue, and its callback errors once the bar
%   is closed. The folder loop runs on the client, so no queue is needed.
%   DRAFT//PRE-DECISIONAL.

arguments
    action (1, 1) string {mustBeMember(action, ["start", "tick", "close"])}
end
arguments (Repeating)
    varargin
end
h = [];
try
    if action == "start"
        s = struct(title=string(varargin{1}), n=varargin{2}, done=0, t0=tic);
        h = waitbar(0, message(s, 0), Name="0%");
        setappdata(h, "p2p_folder_waitbar", s);
        return
    end
    h = varargin{1};
    if isempty(h) || ~isgraphics(h)
        return
    end
    if action == "close"
        delete(h);
        return
    end
    s = getappdata(h, "p2p_folder_waitbar");
    s.done = s.done + 1;
    setappdata(h, "p2p_folder_waitbar", s);
    waitbar(min(s.done/s.n, 1), h, message(s, varargin{2}));
    h.Name = sprintf("%.0f%%", 100*s.done/s.n);
    drawnow limitrate
catch
    % A bar that can't be drawn must not stop path loss that takes days
end
end

function m = message(s, num_failed)
m = sprintf("%s: %d of %d folders", s.title, s.done, s.n);
if num_failed > 0
    m = m + sprintf(" (%d failed)", num_failed);
end
if s.done > 0
    t = toc(s.t0);
    m = {char(m), char("Elapsed " + span(t) + ", Remaining about " + span(t*(s.n - s.done)/s.done))};
else
    m = {char(m), 'Estimate after the first folder'};
end
end

function t = span(sec)
if sec < 60
    t = sprintf("%.0f s", sec);
elseif sec < 3600
    t = sprintf("%.0f min", sec/60);
elseif sec < 48*3600
    t = sprintf("%.1f h", sec/3600);
else
    t = sprintf("%.1f days", sec/86400);
end
end
