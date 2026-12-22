function h = p2p_folder_waitbar_rev1(action, varargin)
%P2P_FOLDER_WAITBAR_REV1 One waitbar for a whole part, ticked after each folder.
%   h = P2P_FOLDER_WAITBAR_REV1("start", title, num_folders,
%   num_done) opens the bar; num_done folders were finished before this run.
%   P2P_FOLDER_WAITBAR_REV1("tick", h, num_failed) counts one more folder
%   and shows the count, the failures, the elapsed time, and an estimate of
%   the time left.
%   P2P_FOLDER_WAITBAR_REV1("close", h) closes it.
%
%   The bar can't stop a run: with no display, h is [] and the other calls
%   do nothing; the same holds after someone closes the bar.
%   The estimate is this run's time per folder times the folders left.
%   Folders finished before the run aren't in the rate, as in part 1 rev14
%   (general_terrestrial_pathloss), which counted only unfinished folders.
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
        s = struct(title=string(varargin{1}), n=varargin{2}, done=varargin{3}, before=varargin{3}, start=datetime("now"));
        h = waitbar(s.done/s.n, message(s, 0), Name=sprintf("%.0f%%", 100*s.done/s.n));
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
ticks = s.done - s.before;
if ticks > 0
    t = seconds(datetime("now") - s.start);
    m = {char(m), char("Elapsed " + span(t) + ", Remaining about " + span(t*(s.n - s.done)/ticks))};
else
    m = {char(m), 'Time estimate after the first folder'};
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
