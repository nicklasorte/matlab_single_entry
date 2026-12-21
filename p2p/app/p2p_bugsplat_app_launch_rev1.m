function p2p_bugsplat_app_launch_rev1()
%P2P_BUGSPLAT_APP_LAUNCH_REV1 Start p2p_bugsplat_app_rev1 and keep a compiled app open until its window closes.
%   The compiled app's main file. A standalone app ends when its main
%   function returns, so this waits for the window.
%
%   DRAFT//PRE-DECISIONAL.
app = p2p_bugsplat_app_rev1;
waitfor(app.UIFigure);
end
