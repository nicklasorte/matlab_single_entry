function h = p2p_waitbar_rev1(action, varargin)
%P2P_WAITBAR_REV1 A named waitbar with a count, elapsed time, and time left.
%   h = P2P_WAITBAR_REV1("start", name, num_steps, num_done) opens a bar.
%   The window's name starts with name, so two open bars can be told apart:
%   part 1 opens "Multi-Folder Pathloss" for the whole part and
%   "Single-Folder ITM" for the folder it's on (Nick, 2026-12-22).
%   Name-value options after num_done:
%     unit    what one step is (default "folders")
%     detail  shown after the name, for example the folder ("")
%     slot    1 (default) or 2; 2 opens below 1, so they don't overlap
%   P2P_WAITBAR_REV1("tick", h, num_failed) counts one more step.
%   P2P_WAITBAR_REV1("close", h) closes it.
%
%   A bar can't stop a run: with no display, h is [] and the other calls
%   do nothing; the same holds after someone closes the bar.
%   MATLAB started with -batch gets no bar either. On a busy Mac, waitbar
%   waited forever for its window there, and the run froze without an error
%   (2026-12-29, two times). Set the environment variable
%   P2P_WAITBAR_IN_BATCH to 1 to draw bars anyway, as the test does.
%   The estimate is this run's time per step times the steps left. Steps
%   finished before the run (num_done) aren't in the rate, as in part 1
%   rev14 (general_terrestrial_pathloss), which counted only unfinished
%   folders.
%
%   Built-ins: waitbar, batchStartupOptionUsed. Considered ParForWaitbarCreateMH_time (lib), which
%   rev14 used: its callback errors once the bar is closed.
%   DRAFT//PRE-DECISIONAL.

arguments
    action (1, 1) string {mustBeMember(action, ["start", "tick", "close"])}
end
arguments (Repeating)
    varargin
end
h = [];
if action == "start" && batchStartupOptionUsed && string(getenv("P2P_WAITBAR_IN_BATCH")) ~= "1"
    return
end
try
    if action == "start"
        s = struct(name=string(varargin{1}), n=varargin{2}, done=varargin{3}, before=varargin{3}, ...
            start=datetime("now"), unit="folders", detail="", slot=1);
        for k = 4:2:numel(varargin)
            s.(varargin{k}) = varargin{k + 1};
        end
        h = waitbar(0, ' ', Name=char(s.name));
        set(findall(h, Type="text"), Interpreter="none");      % folder names have underscores
        if s.slot > 1
            h.Position(2) = h.Position(2) - (s.slot - 1)*1.6*h.Position(4);
        end
        setappdata(h, "p2p_waitbar", s);
        show(h, s, 0);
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
    s = getappdata(h, "p2p_waitbar");
    s.done = s.done + 1;
    setappdata(h, "p2p_waitbar", s);
    show(h, s, varargin{2});
catch
    % A bar that can't be drawn must not stop path loss that takes days
end
end

function show(h, s, num_failed)
% Update the text and the length of the bar
m = s.name + ": ";
if s.detail ~= ""
    m = m + s.detail + ": ";
end
m = m + sprintf("%d of %d %s", s.done, s.n, s.unit);
if num_failed > 0
    m = m + sprintf(" (%d failed)", num_failed);
end
ticks = s.done - s.before;
if ticks > 0
    t = seconds(datetime("now") - s.start);
    m = {char(m), char("Elapsed " + span(t) + ", Remaining about " + span(t*(s.n - s.done)/ticks))};
else
    m = {char(m), 'Time estimate after the first one'};
end
waitbar(min(s.done/s.n, 1), h, m);
h.Name = char(s.name + sprintf(" %.0f%%", 100*s.done/s.n));
drawnow limitrate
end

function t = span(sec)
% A time as text, in s, min, h, or days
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
