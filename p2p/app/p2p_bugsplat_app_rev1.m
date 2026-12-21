classdef p2p_bugsplat_app_rev1 < matlab.apps.AppBase
    %P2P_BUGSPLAT_APP_REV1 7 GHz P2P zones: run a built Rev folder on a server.
    %   The structure of generic_bugsplat_rev2_0.mlapp (Generic_Bugsplat):
    %   pick a Rev folder that's already built and run parts 0 to 2 on it
    %   (wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20), Parallel
    %   or Serial with a worker count, and the same text areas, which the
    %   pipeline writes progress to (disp_progress, disp_multifolder,
    %   disp_randfolder, disp_TextArea_PastText). Check boxes added
    %   (Nick, 2026-12-21): SEADLib ITM DLL, part 0 figures, part 2 zone maps.
    %   The work is in p2p_app_run_rev1, which also runs without the window.
    %   Build: build_p2p_app_rev1. Built Rev folders: init_p2p_rev_folder_rev1,
    %   or run_7ghz_p2p_rev1 with stop_after = "rev_folder".
    %
    %   DRAFT//PRE-DECISIONAL.

    % Properties that correspond to app components
    properties (Access = public)
        UIFigure                      matlab.ui.Figure
        TextArea_RevFolder            matlab.ui.control.TextArea
        tf_recalculatePostPathlossCheckBox  matlab.ui.control.CheckBox
        ServerStatusonZDriveCheckBox  matlab.ui.control.CheckBox
        SEADLibDLLCheckBox            matlab.ui.control.CheckBox
        PlotPart0CheckBox             matlab.ui.control.CheckBox
        PlotPart2CheckBox             matlab.ui.control.CheckBox
        VersionLabel                  matlab.ui.control.Label
        RevLabel                      matlab.ui.control.Label
        MatlabLabel                   matlab.ui.control.Label
        TextArea_PastText             matlab.ui.control.TextArea
        TextArea_RandFolder           matlab.ui.control.TextArea
        TextArea_Multifolder          matlab.ui.control.TextArea
        TitleLabel                    matlab.ui.control.Label
        ParpoolWorkersEditField       matlab.ui.control.NumericEditField
        ParpoolWorkersEditFieldLabel  matlab.ui.control.Label
        TextArea                      matlab.ui.control.TextArea
        Button_SelectSimFolder        matlab.ui.control.Button
        ComputationSelectButtonGroup  matlab.ui.container.ButtonGroup
        SerialButton                  matlab.ui.control.ToggleButton
        ParallelButton                matlab.ui.control.ToggleButton
    end

    methods (Access = public)

        function check_comp(app)
            if app.ParallelButton.Value == 1
                app.ParpoolWorkersEditField.Visible = 'on';
                app.ParpoolWorkersEditFieldLabel.Visible = 'on';
            elseif app.SerialButton.Value == 1
                app.ParpoolWorkersEditField.Visible = 'off';
                app.ParpoolWorkersEditFieldLabel.Visible = 'off';
            end
        end

        function disp_revfolder(app, label1)
            if isvalid(app.TextArea_RevFolder)
                app.TextArea_RevFolder.Value = {char(label1)};
                drawnow limitrate
            end
        end

        function s = settings(app)
            % The window's settings, as p2p_app_run_rev1 takes them
            s = struct( ...
                parallel=logical(app.ParallelButton.Value), ...
                workers=app.ParpoolWorkersEditField.Value, ...
                tf_server_status=logical(app.ServerStatusonZDriveCheckBox.Value), ...
                tf_recalculate=logical(app.tf_recalculatePostPathlossCheckBox.Value), ...
                tf_itm_dll=logical(app.SEADLibDLLCheckBox.Value), ...
                tf_plot_part0=logical(app.PlotPart0CheckBox.Value), ...
                tf_plot=logical(app.PlotPart2CheckBox.Value));
        end

        function r = run_folder(app, rev_folder)
            % Run a built Rev folder with the window's settings; the Run
            % button calls this after the folder picker
            disp_revfolder(app, rev_folder)
            app.Button_SelectSimFolder.Enable = 'off';
            restore = onCleanup(@() set(app.Button_SelectSimFolder, 'Enable', 'on'));
            try
                r = p2p_app_run_rev1(app, string(rev_folder), settings(app));
            catch err
                disp_progress(app, "Error: " + err.message)
                disp_TextArea_PastText(app, char("Error: " + err.identifier))
                if isvalid(app.UIFigure)
                    uialert(app.UIFigure, err.message, 'Run stopped');
                end
                rethrow(err)
            end
        end
    end

    % Callbacks that handle component events
    methods (Access = private)

        % Code that executes after component creation
        function startupFcn(app)
            check_comp(app)
            % Workers: at least 2 GB of RAM each, no more than the cores
            max_cores = feature('numcores');
            app.ParpoolWorkersEditField.Limits = [1 max(max_cores, 1)];
            app.ParpoolWorkersEditField.Value = p2p_worker_count_rev1(max_cores);
            app.SEADLibDLLCheckBox.Value = ispc;
        end

        % Button pushed function: Button_SelectSimFolder
        function Button_SelectSimFolderPushed(app, event) %#ok<INUSD>
            start = pwd;
            if isfolder('Z:\')
                start = 'Z:\';
            end
            rev_folder = uigetdir(start, 'Select a built Rev folder');
            if isequal(rev_folder, 0)
                return
            end
            try
                run_folder(app, rev_folder);
            catch
                % shown in the window by run_folder
            end
        end

        % Selection changed function: ComputationSelectButtonGroup
        function ComputationSelectButtonGroupSelectionChanged(app, event) %#ok<INUSD>
            check_comp(app)
        end
    end

    % Component initialization
    methods (Access = private)

        % Create UIFigure and components
        function createComponents(app)

            % Create UIFigure and hide until all components are created
            app.UIFigure = uifigure('Visible', 'off');
            app.UIFigure.Position = [100 100 500 610];
            app.UIFigure.Name = '7 GHz P2P Bug Splat';

            % Create ComputationSelectButtonGroup
            app.ComputationSelectButtonGroup = uibuttongroup(app.UIFigure);
            app.ComputationSelectButtonGroup.SelectionChangedFcn = createCallbackFcn(app, @ComputationSelectButtonGroupSelectionChanged, true);
            app.ComputationSelectButtonGroup.Title = 'Computation Select';
            app.ComputationSelectButtonGroup.Position = [251 480 123 84];

            % Create ParallelButton
            app.ParallelButton = uitogglebutton(app.ComputationSelectButtonGroup);
            app.ParallelButton.Text = 'Parallel';
            app.ParallelButton.Position = [11 31 100 22];
            app.ParallelButton.Value = true;

            % Create SerialButton
            app.SerialButton = uitogglebutton(app.ComputationSelectButtonGroup);
            app.SerialButton.Text = 'Serial';
            app.SerialButton.Position = [11 10 100 22];

            % Create Button_SelectSimFolder
            app.Button_SelectSimFolder = uibutton(app.UIFigure, 'push');
            app.Button_SelectSimFolder.ButtonPushedFcn = createCallbackFcn(app, @Button_SelectSimFolderPushed, true);
            app.Button_SelectSimFolder.FontSize = 16;
            app.Button_SelectSimFolder.Position = [20 311 201 31];
            app.Button_SelectSimFolder.Text = 'Select Sim Folder and Run';

            % Create TextArea
            app.TextArea = uitextarea(app.UIFigure);
            app.TextArea.Position = [9 349 469 56];

            % Create ParpoolWorkersEditFieldLabel
            app.ParpoolWorkersEditFieldLabel = uilabel(app.UIFigure);
            app.ParpoolWorkersEditFieldLabel.HorizontalAlignment = 'right';
            app.ParpoolWorkersEditFieldLabel.Position = [382 541 50 22];
            app.ParpoolWorkersEditFieldLabel.Text = 'Workers';

            % Create ParpoolWorkersEditField
            app.ParpoolWorkersEditField = uieditfield(app.UIFigure, 'numeric');
            app.ParpoolWorkersEditField.Limits = [1 64];
            app.ParpoolWorkersEditField.RoundFractionalValues = 'on';
            app.ParpoolWorkersEditField.Position = [394 514 40 22];
            app.ParpoolWorkersEditField.Value = 1;

            % Create TitleLabel
            app.TitleLabel = uilabel(app.UIFigure);
            app.TitleLabel.HorizontalAlignment = 'center';
            app.TitleLabel.FontSize = 20;
            app.TitleLabel.FontWeight = 'bold';
            app.TitleLabel.Position = [10 573 476 26];
            app.TitleLabel.Text = 'Bug Splat: 7 GHz P2P: Pop 2023';

            % Create TextArea_Multifolder
            app.TextArea_Multifolder = uitextarea(app.UIFigure);
            app.TextArea_Multifolder.Position = [231 315 247 23];

            % Create TextArea_RandFolder
            app.TextArea_RandFolder = uitextarea(app.UIFigure);
            app.TextArea_RandFolder.Position = [13 248 466 25];

            % Create TextArea_PastText
            app.TextArea_PastText = uitextarea(app.UIFigure);
            app.TextArea_PastText.Position = [12 40 474 197];

            % Create MatlabLabel
            app.MatlabLabel = uilabel(app.UIFigure);
            app.MatlabLabel.VerticalAlignment = 'top';
            app.MatlabLabel.FontWeight = 'bold';
            app.MatlabLabel.Position = [10 19 89 22];
            app.MatlabLabel.Text = 'Matlab 2025b';

            % Create RevLabel
            app.RevLabel = uilabel(app.UIFigure);
            app.RevLabel.VerticalAlignment = 'top';
            app.RevLabel.Position = [436 19 46 22];
            app.RevLabel.Text = 'Rev 1';

            % Create VersionLabel
            app.VersionLabel = uilabel(app.UIFigure);
            app.VersionLabel.HorizontalAlignment = 'right';
            app.VersionLabel.VerticalAlignment = 'top';
            app.VersionLabel.Position = [119 7 360 22];
            app.VersionLabel.Text = 'Wrapper 20: part 0 rev13, part 1 rev17, part 2 rev16';

            % Create tf_recalculatePostPathlossCheckBox
            app.tf_recalculatePostPathlossCheckBox = uicheckbox(app.UIFigure);
            app.tf_recalculatePostPathlossCheckBox.Text = 'tf_recalculate (Post Pathloss)';
            app.tf_recalculatePostPathlossCheckBox.Position = [16 531 220 22];

            % Create ServerStatusonZDriveCheckBox
            app.ServerStatusonZDriveCheckBox = uicheckbox(app.UIFigure);
            app.ServerStatusonZDriveCheckBox.Text = 'Server Status on Z Drive';
            app.ServerStatusonZDriveCheckBox.Position = [16 509 220 22];
            app.ServerStatusonZDriveCheckBox.Value = true;

            % Create SEADLibDLLCheckBox
            app.SEADLibDLLCheckBox = uicheckbox(app.UIFigure);
            app.SEADLibDLLCheckBox.Text = 'SEADLib ITM DLL (C:\USGS)';
            app.SEADLibDLLCheckBox.Tooltip = 'Path loss with SEADLib and the USGS terrain in C:\USGS (Windows). Clear it to use matlab_itm.';
            app.SEADLibDLLCheckBox.Position = [16 487 220 22];

            % Create PlotPart0CheckBox
            app.PlotPart0CheckBox = uicheckbox(app.UIFigure);
            app.PlotPart0CheckBox.Text = 'Part 0 figures';
            app.PlotPart0CheckBox.Tooltip = 'Antenna patterns and the buffer and grid maps (about 4 s a location)';
            app.PlotPart0CheckBox.Position = [16 465 220 22];

            % Create PlotPart2CheckBox
            app.PlotPart2CheckBox = uicheckbox(app.UIFigure);
            app.PlotPart2CheckBox.Text = 'Part 2 zone maps';
            app.PlotPart2CheckBox.Position = [16 443 220 22];

            % Create TextArea_RevFolder
            app.TextArea_RevFolder = uitextarea(app.UIFigure);
            app.TextArea_RevFolder.Position = [13 276 465 27];

            % Show the figure after all components are created
            app.UIFigure.Visible = 'on';
        end
    end

    % App creation and deletion
    methods (Access = public)

        % Construct app
        function app = p2p_bugsplat_app_rev1

            % Create UIFigure and components
            createComponents(app)

            % Register the app with App Designer
            registerApp(app, app.UIFigure)

            % Execute the startup function
            runStartupFcn(app, @startupFcn)

            if nargout == 0
                clear app
            end
        end

        % Code that executes before app deletion
        function delete(app)

            % Delete UIFigure when app is deleted
            delete(app.UIFigure)
        end
    end
end
