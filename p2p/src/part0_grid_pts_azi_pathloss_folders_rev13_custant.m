function part0_grid_pts_azi_pathloss_folders_rev13_custant(app,sim_number,tx_height_m,bs_eirp_reductions,grid_spacing,rev_folder,tf_server_status,cell_sim_data,array_dist_pl,sim_scale_factor,tf_clutter,FreqMHz,tf_recalc,tf_plot_part0)
%PART0_GRID_PTS_AZI_PATHLOSS_FOLDERS_REV13_CUSTANT Part 0 with a simulation limit option.
%   Rev13 (PLAN_sim_size.md, Nick 2026-12-19) adds one choice on top of rev12,
%   read per location from cell_sim_data by location_sim_inputs_rev2:
%     sizing_mode 0 (default): the reach on each azimuth is the Rev folder's
%       area-mode distance times sim_scale_factor, exactly as rev12.
%     sizing_mode 1: the reach is reach_bound_rev1's limit (smooth earth,
%       bound_height_factor x both antenna heights, required path loss plus
%       bound_margin_db; defaults 2 and 20 dB), saved as
%       <data_label1>_reach_bound.mat. sim_scale_factor isn't used.
%   The reach goes into wider_keyhole(:,3), so the buffer and the grid
%   points (radial or square) are made inside it. A requirement the table
%   doesn't reach stops with p2p:ReachBound instead of pausing (red team
%   RT-18, which also compared the wrong column). part0_rev = 'rev13'.
%     tf_fspl_cut 1 (default 0; P2P sets 1): with either mode, each
%       azimuth's reach stops where free-space loss equals the required path
%       loss plus fspl_allowance_db (part0_free_space_reach_rev1; Nick,
%       2026-12-23). The table and wider_keyhole then have a fourth column,
%       the reach without the cut. No terrain is used.
%   <data_label1>_base_protection_pts.mat is rewritten from the row every
%   time a location is computed (red team RT-08; rev12 wrote it only when
%   missing).
%   Vectorized helpers, each tested equal to the loop version it replaces
%   (tests/test_part0_helpers_vectorized.m): itu_antenna_appendix8_annex3_rev2 (superseded 2026-12-21 by
%   part0_appendix8_pattern_rev1, which calls matlab_antenna_patterns),
%   part0_appendix8_azi_gain_rev2 (also wraps the azimuth at 360, RT-17),
%   base_buffer_azi_multi_rev5, and
%   part0_grid_points_rev2 (wrapper_grid_points_rev3_outside_USA,
%   grid_points_app_rev2, curvspace_app_rev2).
%   Everything below is rev12's description.
%
%PART0_GRID_PTS_AZI_PATHLOSS_FOLDERS_REV12_CUSTANT Part 0 with its own threshold and the new F.1245 pattern.
%   Same inputs, outputs, and files as part 0 rev11 (and rev10, Generic_Bugsplat
%   d276db5 as copied into matlab_single_entry lib/ at 0e2928f), plus one file
%   per location, <data_label1>_dpa_threshold.mat. Changes from rev11:
%     1. Threshold: part0_dpa_threshold_rev1 computes dpa_threshold and the
%        boresight required_pathloss from the cell_sim_data columns
%        (rx_if_bw_mhz, Noise_TempK, in_ratio, X_POL_dB, rx_ant_gain_mb,
%        fdr_dB) and bs_eirp_reductions, with the rev109 formula, instead of
%        reading required_pathloss from cell_sim_data.
%     2. Antenna: for Antenna_Pattern_Str 'itu_antenna_f1245',
%        part0_f1245_pattern_rev1 builds the gain by azimuth with
%        antenna_f1245_rev1 from the site's diameter and gain at the
%        location's FreqMHz (the same frequency ITM uses), at the exact
%        angle off gs_azimuth. That replaces
%        calc_antenna_f1245_rev1 with the 1.8 m placeholder and the
%        circshift rotation.
%     3. Run inputs per location: location_sim_inputs_rev1 pulls the run
%        inputs (reliability, confidence, FreqMHz, Tpol, grid_spacing,
%        mitigation_dB, tx_height_m, bs_eirp_reductions, sim_scale_factor,
%        tf_clutter, max_itm_dist_km) from the location's cell_sim_data row.
%        The inputs of this function and the Rev folder's files are the
%        fallback for a missing column or a blank cell. Part 0 saves them as
%        <data_label1>_sim_inputs.mat for parts 1 and 2, with the whole row
%        (part0_row) and part0_rev = 'rev12'. A completion marker counts only
%        when that file matches the row as it is now, so an edited row or a
%        folder finished by an earlier revision is recomputed. The area-mode table
%        (array_dist_pl) is one per Rev folder, so a location whose FreqMHz,
%        reliability, tx_height_m, or max_itm_dist_km differs from the Rev
%        folder's stops with p2p:AreaTable.
%     4. tf_recalc (last input, default 0): 1 ignores the status file, the
%        completion markers, and the square-grid cache, and recomputes every
%        location from scratch (Nick, 2026-12-19).
%   Rev11's change stays: one receive point gets radials anchored on
%   gs_azimuth, more get the square grid (part0_grid_points_rev1).



%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Function:
if nargin<13
    tf_recalc=0;   %%%%%%%Rev12: 1 recomputes every location from scratch
end
if nargin<14
    tf_plot_part0=0;   %%%%%%%1 saves part 0's figures (antenna patterns, buffer and grid maps); 0 skips them (Nick, 2026-12-21)
end
server_status_rev3(app, tf_server_status)
cell_status_filename=strcat('cell_',num2str(sim_number),'_grid_points_status.mat')
label_single_filename=strcat('file_',num2str(sim_number),'_grid_points_status')
checkout_filename=strcat('TF_checkout',num2str(sim_number),'_grid_points_status.mat')


%%%%%%%%%%%%%Need to feed in the the folder names we need
data_label_idx=find(matches(cell_sim_data(1,:),'data_label1'));
create_folder_names=cell_sim_data(2:end,data_label_idx);

tf_update_cell_status=0;
sim_folder='';  %%%%%Empty sim_folder to not update.
[cell_status]=checkout_cell_status_rev1(app,checkout_filename,cell_status_filename,sim_folder,create_folder_names,tf_update_cell_status);
disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 19'))

%%%[cell_status]=initialize_or_load_generic_status_expand_rev3(app,cell_status_filename,create_folder_names);
%%%%%%%Rev12: a location counts as done only if part 0 rev12 saved its inputs for the row as it is now (red team RT-03).
%%%%%%%tf_recalc=1 counts none as done, so every location is recomputed from scratch.
tf_reset=false(size(cell_status,1),1);
for status_idx=1:1:size(cell_status,1)
    if cell_status{status_idx,2}==0
        continue
    end
    status_label=cell_status{status_idx,1};
    status_row_idx=find(matches(cell_sim_data(:,1),status_label));
    saved_file=fullfile(rev_folder,status_label,strcat(status_label,'_sim_inputs.mat'));
    tf_current=false;
    if tf_recalc==0 && isscalar(status_row_idx) && isfile(saved_file)
        saved_part0=load(saved_file);
        tf_current=isfield(saved_part0,'part0_rev') && strcmp(saved_part0.part0_rev,'rev13') ...
            && isfield(saved_part0,'part0_row') && isequaln(saved_part0.part0_row,cell_sim_data(status_row_idx,:));
    end
    tf_reset(status_idx)=~tf_current;
end
if any(tf_reset)
    disp_TextArea_PastText(app,strcat('Part0: recomputing ',num2str(sum(tf_reset)),' location(s) (tf_recalc, an edited row, or another revision)'))
    cell_status(tf_reset,2)={0};
    for save_try=1:1:10
        try
            save(cell_status_filename,'cell_status')
            break
        catch save_err
            if save_try==10
                rethrow(save_err)
            end
            pause(1)
        end
    end
end
zero_idx=find(cell2mat(cell_status(:,2))==0);
size(create_folder_names)
size(cell_status)
size(zero_idx)
disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 26'))

if ~isempty(zero_idx)==1
    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 29'))
    temp_folder_names=create_folder_names(zero_idx);
    num_folders=length(temp_folder_names);

    %%%%%%%%Pick a random folder and go to the folder to do the sim
    RandStream.setGlobalStream(process_rand_stream_rev1());  %%%%%%%Red team RT-06 (2026-12-21): a seed per process, not sum(100*clock), which repeats across start times
    [tf_ml_toolbox]=check_ml_toolbox(app);
    if tf_ml_toolbox==1
        array_rand_folder_idx=randsample(num_folders,num_folders,false);
    else
        array_rand_folder_idx=randperm(num_folders);
    end
    temp_folder_names(array_rand_folder_idx)
    disp_randfolder(app,num2str(array_rand_folder_idx'))
    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 43'))
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    if batchStartupOptionUsed   %%%%%%%2026-12-29: no bar in matlab -batch. On a busy Mac, waitbar waited forever for its window there, and the run froze
        multi_hWaitbar=[];
        multi_hWaitbarMsgQueue=parallel.pool.DataQueue;
    else
        [multi_hWaitbar,multi_hWaitbarMsgQueue]= ParForWaitbarCreateMH_time('Multi-Folder Grid Points: ',num_folders);    %%%%%%% Create ParFor Waitbar
    end
    %%%%%%%Rev12: the Rev folder's run inputs, the fallback when a location's cell_sim_data row has none
    rev_inputs=struct('FreqMHz',FreqMHz,'grid_spacing',grid_spacing,'tx_height_m',tx_height_m,'bs_eirp_reductions',bs_eirp_reductions,'sim_scale_factor',sim_scale_factor,'tf_clutter',tf_clutter);
    for rev_name=["reliability","confidence","Tpol","mitigation_dB","max_itm_dist_km"]
        rev_file=fullfile(rev_folder,strcat(rev_name,'.mat'));
        if isfile(rev_file)
            rev_inputs.(rev_name)=load(rev_file,rev_name).(rev_name);
        end
    end
    for folder_idx=1:1:num_folders
        disp_TextArea_PastText(app,strcat('Part0 Grid Points:',num2str(num_folders-folder_idx)))
        disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 48'))
        %%%%%%%%Before going to the sim folder, check one last time if we
        %%%%%%%%need to go to it, since another server may have already
        %%%%%%%%checked.
        %%%%%%%%%%%%%%%%%%%%%%This might be killing us with this cell_status check.

        %%%%%%%%%%%%%%Check cell_status
        tf_update_cell_status=0;
        sim_folder='';
        [cell_status]=checkout_cell_status_rev1(app,checkout_filename,cell_status_filename,sim_folder,create_folder_names,tf_update_cell_status);
        disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 58'))

        sim_folder=temp_folder_names{array_rand_folder_idx(folder_idx)};
        temp_cell_idx=find(strcmp(cell_status(:,1),sim_folder)==1);

        if cell_status{temp_cell_idx,2}==0
            disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 64'))
            %%%%%%%%%%Calculate
            for retry_try=1:1:10   % bounded: an unattended server must not hang here
                try
                    cd(rev_folder)
                    break
                catch retry_err
                    if retry_try==10
                        rethrow(retry_err)
                    end
                    pause(0.1)
                end
            end
            disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 77'))

            %%%%%%Check to see if we need to make a new folder
            [~,folder_names,~]=check_rev_folders(app,rev_folder);
            folder_row_idx=find(matches(folder_names,sim_folder));
            if isempty(folder_row_idx)
                %%%%%'Create the folder'
                for retry_try=1:1:10   % bounded: an unattended server must not hang here
                    try
                        [status,msg]=mkdir(sim_folder);
                        assert(status,'p2p:Part0Folder','Part 0 could not make the folder %s: %s',sim_folder,msg)
                        break
                    catch retry_err
                        if retry_try==10
                            rethrow(retry_err)
                        end
                        pause(0.1)
                    end
                end
            end
            disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 89'))

            %%%%%%%%%%%%%%Go to the folder
            for retry_try=1:1:10   % bounded: an unattended server must not hang here
                try
                    cd(sim_folder)
                    break
                catch retry_err
                    if retry_try==10
                        rethrow(retry_err)
                    end
                    pause(0.1)
                end
            end
            disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 103'))

            disp_multifolder(app,sim_folder)
            data_label1=sim_folder;

            %%%%%%Check for the tf_complete file
            complete_filename=strcat(data_label1,'_',label_single_filename,'.mat'); %%%This is a marker for me
            [var_exist]=persistent_var_exist_with_corruption(app,complete_filename);
            disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 111'))
            if tf_recalc==1   %%%%%%%Rev12: recompute from scratch, whatever files are there
                var_exist=0;
                delete(strcat(data_label1,'_grid_points_*.mat'))   %%%%%%square-grid cache
                delete(strcat(data_label1,'_base_buffer_*.mat'))   %%%%%%Red team RT-02: the buffer cache too
            end
            %%%%%%%Rev12: a marker counts only if part 0 rev12 wrote it for this row as it is now (red team RT-03)
            if var_exist==2
                marker_row_idx=find(matches(cell_sim_data(:,1),sim_folder));
                tf_marker_current=false;
                if isscalar(marker_row_idx) && isfile(strcat(data_label1,'_sim_inputs.mat'))
                    saved_part0=load(strcat(data_label1,'_sim_inputs.mat'));
                    tf_marker_current=isfield(saved_part0,'part0_rev') && strcmp(saved_part0.part0_rev,'rev13') ...
                        && isfield(saved_part0,'part0_row') && isequaln(saved_part0.part0_row,cell_sim_data(marker_row_idx,:));
                end
                if ~tf_marker_current
                    disp_TextArea_PastText(app,strcat('Part0: ',data_label1,' recomputed (marker from another revision or the row changed)'))
                    var_exist=0;
                end
            end
            if var_exist==2
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 113'))
                for retry_try=1:1:10   % bounded: an unattended server must not hang here
                    try
                        cd(rev_folder)
                        break
                    catch retry_err
                        if retry_try==10
                            rethrow(retry_err)
                        end
                        pause(0.1)
                    end
                end

                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 126'))
                %%%%%%%%Update the cell_status
                tf_update_cell_status=1;
                tic;
                [~]=checkout_cell_status_rev1(app,checkout_filename,cell_status_filename,sim_folder,create_folder_names,tf_update_cell_status);
                toc;
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 132'))
            else
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 134'))
                data_row_idx=find(matches(cell_sim_data(:,1),sim_folder));
                if isempty(data_row_idx)
                    error('p2p:Part0Data','Part 0: %s is not in cell_sim_data.',sim_folder)
                end
                temp_single_cell_sim_data=cell_sim_data(data_row_idx,:);
                data_header=cell_sim_data(1,:)';
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 142'))


                %%%%%%%%%%Check for data, at least save it.
                %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
                pp_pt_idx=find(matches(data_header,'base_protection_pts'))
                base_protection_pts=temp_single_cell_sim_data{pp_pt_idx}
                filename_base_protection_pts=strcat(data_label1,'_base_protection_pts.mat');
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 151'))
                %%%%%%%Rev13: always rewrite from the row (red team RT-08), so a corrected receive point reaches parts 1 and 2
                for save_try=1:1:10
                    try
                        save(filename_base_protection_pts,'base_protection_pts')
                        break
                    catch save_err
                        if save_try==10
                            rethrow(save_err)
                        end
                        pause(0.1)
                    end
                end
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 165'))

                poly_idx=find(matches(data_header,'base_polygon'))
                base_polygon=temp_single_cell_sim_data{poly_idx};
                filename_base_polygon=strcat(data_label1,'_base_polygon.mat');
                [var_exist_base_poly]=persistent_var_exist_with_corruption(app,filename_base_polygon);
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 171'))
                if var_exist_base_poly~=2
                    for retry_try=1:1:10   % bounded: an unattended server must not hang here
                        try
                            save(filename_base_polygon,'base_polygon')
                            break
                        catch retry_err
                            if retry_try==10
                                rethrow(retry_err)
                            end
                            pause(0.1)
                        end
                    end
                end
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 185'))
                %%%%%%%Rev12: this location's run inputs, from its cell_sim_data row
                sim_inputs=location_sim_inputs_rev2(app,temp_single_cell_sim_data,data_header,rev_inputs);
                FreqMHz=sim_inputs.FreqMHz;
                grid_spacing=sim_inputs.grid_spacing;
                tx_height_m=sim_inputs.tx_height_m;
                bs_eirp_reductions=sim_inputs.bs_eirp_reductions;
                sim_scale_factor=sim_inputs.sim_scale_factor;
                tf_clutter=sim_inputs.tf_clutter;
                sizing_mode=sim_inputs.sizing_mode;   %%%%%%%Rev13: 0 factor, 1 bound
                for area_name=["FreqMHz","reliability","tx_height_m","max_itm_dist_km"]
                    if isfield(rev_inputs,area_name) && ~isequal(sim_inputs.(area_name),rev_inputs.(area_name))
                        error('p2p:AreaTable','%s: %s is %s in cell_sim_data but the Rev folder''s area-mode table uses %s.',data_label1,area_name,mat2str(sim_inputs.(area_name)),mat2str(rev_inputs.(area_name)))
                    end
                end
                filename_sim_inputs=strcat(data_label1,'_sim_inputs.mat');
                %%%%%%%Rev13: the old marker and point list go before the new row is saved. Otherwise a run that stops
                %%%%%%%part way leaves the new row beside the old marker, and the next run skips the site with the old grid
                for old_file=string({complete_filename,strcat(data_label1,'_sim_array_list_bs.mat')})
                    if isfile(old_file)
                        delete(old_file)
                        assert(~isfile(old_file),'p2p:Part0Data','Part 0 could not delete the old file %s.',old_file)
                    end
                end
                for save_try=1:1:10
                    try
                        part0_row=temp_single_cell_sim_data; %#ok<NASGU>
                        part0_rev='rev13'; %#ok<NASGU>
                        save(filename_sim_inputs,'sim_inputs','part0_row','part0_rev')
                        break
                    catch save_err
                        if save_try==10
                            rethrow(save_err)
                        end
                        pause(1)
                    end
                end

                %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
                %%%%%%%Step 0. Calculate the pathloss as a function of azimuth
                min_azi_idx=find(matches(data_header,'min_azimuth'))
                min_azimuth=temp_single_cell_sim_data{min_azi_idx};

                max_azi_idx=find(matches(data_header,'max_azimuth'))
                max_azimuth=temp_single_cell_sim_data{max_azi_idx};

                ant_bw_idx=find(matches(data_header,'ant_hor_beamwidth'))
                ant_beamwidth=temp_single_cell_sim_data{ant_bw_idx};

                min_ant_idx=find(matches(data_header,'min_ant_loss'))
                min_ant_loss=temp_single_cell_sim_data{min_ant_idx};%     % % 12) Main to side gain:

                %%%%%%%Rev12: part 0 defines the threshold from the cell_sim_data columns (rev109 formula)
                [dpa_threshold,required_pathloss]=part0_dpa_threshold_rev1(app,temp_single_cell_sim_data,data_header,bs_eirp_reductions);
                re_path_idx=find(matches(data_header,'required_pathloss'));
                stored_required_pathloss=temp_single_cell_sim_data{re_path_idx};
                if ~isequal(stored_required_pathloss,required_pathloss)
                    disp_TextArea_PastText(app,strcat('Part0: required_pathloss in cell_sim_data (',num2str(stored_required_pathloss),' dB) replaced by part 0''s (',num2str(required_pathloss),' dB)'))
                end
                filename_dpa_threshold=strcat(data_label1,'_dpa_threshold.mat');
                for save_try=1:1:10
                    try
                        save(filename_dpa_threshold,'dpa_threshold','required_pathloss','bs_eirp_reductions')
                        break
                    catch save_err
                        if save_try==10
                            rethrow(save_err)
                        end
                        pause(1)
                    end
                end

                tf_cust_ant_idx=find(matches(data_header,'TF_Custom_Ant_Pattern'));
                tf_custom_ant_pat=temp_single_cell_sim_data{tf_cust_ant_idx};

                tf_ant_square_idx=find(matches(data_header,'tf_ant_square'));
                tf_ant_square_pattern=temp_single_cell_sim_data{tf_ant_square_idx}

                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 207'))
                temp_str_ant_pattern='';   %%%%%%%Red team RT-01 (2026-12-21): every location starts with no pattern name, so a non-custom row neither errors nor inherits the last row's name
                if tf_custom_ant_pat==1
                    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 209'))
                    col_ant_pat_str_idx=find(matches(data_header,'Antenna_Pattern_Str'));
                    temp_str_ant_pattern=temp_single_cell_sim_data{col_ant_pat_str_idx};
                    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Antenna Pattern
                    if any(matches(temp_str_ant_pattern,["itu_antenna_f1245","itu_antenna_f699","fcc_101_115_cat_a","ntia_5_3_5","manufacturer_fb"]))   %%%%%%%2026-12-22: every normalized pattern (PLAN_antenna_backlobe.md)
                        disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 214'))
                        %%%%%%%%%%%%ITU-R F.1245
                        col_ant_gain_idx=find(matches(data_header,'rx_ant_gain_mb'));
                        Gmax_dBi=temp_single_cell_sim_data{col_ant_gain_idx};
             
                        %%%%%%%Rev12: antenna_f1245_rev1 with the site's diameter and receive frequency, at the exact angle off gs_azimuth
                        [custom_antenna_pattern,rx_pattern]=part0_rx_pattern_rev1(app,temp_single_cell_sim_data,data_header,FreqMHz);   %%%%%%%itu_antenna_f1245 is exactly part0_f1245_pattern_rev1's table
                        phi_deg=rx_pattern.phi_deg;
                        G_dBi=rx_pattern.gain_phi_dbi;
                        for save_try=1:1:10   % bounded: an unattended server must not hang here
                            try
                                save(strcat(data_label1,'_rx_pattern.mat'),'rx_pattern')
                                break
                            catch save_err
                                if save_try==10
                                    rethrow(save_err)
                                end
                                pause(0.1)
                            end
                        end
                        if abs(max(custom_antenna_pattern(:,2))-Gmax_dBi)>1e-9
                            error('p2p:Part0Pattern','%s: %s peak %.4f dBi is not rx_ant_gain_mb %.4f dBi.',data_label1,temp_str_ant_pattern,max(custom_antenna_pattern(:,2)),Gmax_dBi)
                        end
                        % figure;
                        % hold on
                        % plot(radar_ant_array(:,1),radar_ant_array(:,2),'-ok')
                        % plot(mod_neg_ant_array(:,1),mod_neg_ant_array(:,2),'-sr')
                        % plot(custom_antenna_pattern(:,1),custom_antenna_pattern(:,2),'-g')

                        %%%%%%%%%%%%%%Plot and Save
                        if tf_plot_part0==1   %%%%%%%figures only when asked (Nick, 2026-12-21)
                            fig1=figure;
                            hold on;
                            plot(phi_deg,G_dBi,'-b')
                            xlabel('Elevation [Degree]')
                            ylabel('Antenna Gain')
                            grid on;
                            title({strcat(data_label1,': ',temp_str_ant_pattern)},'Interpreter','none')
                            filename1=strcat(data_label1,'_',temp_str_ant_pattern,'.png');
                            for retry_try=1:1:10   % bounded: an unattended server must not hang here
                                try
                                    saveas(gcf,char(filename1))
                                    break
                                catch retry_err
                                    if retry_try==10
                                        rethrow(retry_err)
                                    end
                                    pause(0.1)
                                end
                            end
                            close(fig1)
                        end


                        %%%%%%%%%%%%%%Plot and Save
                        if tf_plot_part0==1   %%%%%%%figures only when asked (Nick, 2026-12-21)
                            fig1=figure;
                            hold on;
                            plot(custom_antenna_pattern(:,1),custom_antenna_pattern(:,2),'-b')
                            xlabel('Azimuth [Degree]')
                            ylabel('Antenna Gain')
                            grid on;
                            filename1=strcat(data_label1,'_custom_ant_gain.png');
                            for retry_try=1:1:10   % bounded: an unattended server must not hang here
                                try
                                    saveas(gcf,char(filename1))
                                    break
                                catch retry_err
                                    if retry_try==10
                                        rethrow(retry_err)
                                    end
                                    pause(0.1)
                                end
                            end
                            close(fig1)
                        end

                        %
                        % figure;
                        % hold on;
                        % plot(phi_deg,G_dBi);
                        % xlabel('Off-axis angle \phi (degrees)');
                        % ylabel('Gain G(\phi) (dBi)');
                        % grid on;
                        disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 299'))


                    elseif matches(temp_str_ant_pattern,'itu_antenna_appendix8_annex3')
                        %%%%%%%%%ITU_AP8_AN3 %%%%2020 Appendix 8, Annex 3
                        col_ant_dia_idx=find(matches(data_header,'ant_diamter_m'));
                        temp_ant_diamter=temp_single_cell_sim_data{col_ant_dia_idx};
                        ant_diamter_m=temp_ant_diamter %%%%%meters
                        col_ant_gain_idx=find(matches(data_header,'rx_ant_gain_mb'));
                        temp_ant_gain=temp_single_cell_sim_data{col_ant_gain_idx};
                        ant_gain_dBi=temp_ant_gain; %%%%%%%%dBi
                        array_ant_phi=0:0.1:180; %%%%%%%The steps to calculate antenna pattern
                        [array_ant_gain]=part0_appendix8_pattern_rev1(FreqMHz,ant_diamter_m,ant_gain_dBi,array_ant_phi);   %%%%%%%matlab_antenna_patterns antenna_ap8_annex3_rev1 (equations by D/lambda; Nick, 2026-12-21)


                        %%%%%%%%%%%%%%Plot and Save
                        if tf_plot_part0==1   %%%%%%%figures only when asked (Nick, 2026-12-21)
                            fig1=figure;
                            hold on;
                            plot(array_ant_gain(:,1),array_ant_gain(:,2),'-b')
                            xlabel('Elevation [Degree]')
                            ylabel('Antenna Gain')
                            grid on;
                            title({strcat(data_label1,': itu antenna appendix8 annex3')})
                            filename1=strcat(data_label1,'_itu_antenna_appendix8_annex3.png');
                            for retry_try=1:1:10   % bounded: an unattended server must not hang here
                                try
                                    saveas(gcf,char(filename1))
                                    break
                                catch retry_err
                                    if retry_try==10
                                        rethrow(retry_err)
                                    end
                                    pause(0.1)
                                end
                            end
                            close(fig1)
                        end


                        % % % % % % % % % %%%%%%%%%%%This should probably be done on the server, since the
                        % % % % % % % % % %%%%%%%%%%%antenna patterns will increase the cell_sim_data to a large
                        % % % % % % % % % %%%%%%%%%%%size

                        col_gs_azimuth_idx=find(matches(data_header,'gs_azimuth'));
                        gs_azimuth=temp_single_cell_sim_data{col_gs_azimuth_idx};
                        col_gs_elevation_idx=find(matches(data_header,'gs_elevation'));
                        gs_elevation=temp_single_cell_sim_data{col_gs_elevation_idx};

                        %%%%%%%Rev13: both azimuth loops vectorized in part0_appendix8_azi_gain_rev2, which also wraps the azimuth difference at 360 (RT-17)
                        array_azi=0:1:360;
                        array_azi_gain=part0_appendix8_azi_gain_rev2(app,array_ant_gain,gs_azimuth,gs_elevation,tf_ant_square_pattern);   %%%%%%%wraps the azimuth at 360
                        custom_antenna_pattern=horzcat(array_azi',array_azi_gain);

                        %%%%%%%%%%%%%%Plot and Save
                        if tf_plot_part0==1   %%%%%%%figures only when asked (Nick, 2026-12-21)
                            fig1=figure;
                            hold on;
                            plot(array_azi,array_azi_gain,'-b')
                            xlabel('Azimuth [Degree]')
                            ylabel('Antenna Gain')
                            grid on;
                            title({strcat(data_label1,':  gs azimuth:',num2str(round(gs_azimuth)),':  gs elevation:',num2str(round(gs_elevation)))})
                            filename1=strcat(data_label1,'_custom_ant_gain.png');
                            for retry_try=1:1:10   % bounded: an unattended server must not hang here
                                try
                                    saveas(gcf,char(filename1))
                                    break
                                catch retry_err
                                    if retry_try==10
                                        rethrow(retry_err)
                                    end
                                    pause(0.1)
                                end
                            end
                            close(fig1)
                        end
                    else
                        error('p2p:Part0Pattern','Part 0: %s needs a custom antenna pattern type that part 0 does not handle.',data_label1)
                    end
                    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 304'))

                    for retry_try=1:1:10   % bounded: an unattended server must not hang here
                        try
                            save(strcat(data_label1,'_custom_antenna_pattern.mat'),'custom_antenna_pattern')
                            break
                        catch retry_err
                            if retry_try==10
                                rethrow(retry_err)
                            end
                            pause(1)
                        end
                    end
                    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 316'))
                end

                if tf_custom_ant_pat==0
                    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 310'))
                    %%%%%%%%%%Add Radar Antenna Pattern: Offset from 0 degrees and loss in dB
                    array_azi=0:1:360;
                    if ant_beamwidth==360
                        custom_antenna_pattern=array_azi';
                        ant_gain_idx=find(matches(data_header,'rx_ant_gain_mb'));
                        ant_gain=temp_single_cell_sim_data{ant_gain_idx}
                        custom_antenna_pattern(:,2)=ant_gain;
                    else
                        %%%%%%%%%%%Note, this is not STATGAIN
                        [radar_ant_array]=horizontal_antenna_loss_app(app,ant_beamwidth,min_ant_loss);
                        neg_ant_array=flipud(radar_ant_array([2:end],:));
                        neg_ant_array(:,1)=-1*neg_ant_array(:,1);
                        mod_neg_ant_array=neg_ant_array;
                        mod_neg_ant_array(:,1)=mod(neg_ant_array(:,1),360);

                        min_neg_azi=min(mod_neg_ant_array(:,1));
                        neg_nn1_idx=nearestpoint_app(app,min_neg_azi,array_azi,'previous'); %%%%Use this one
                        %%%%neg_nn2_idx=nearestpoint_app(app,min_neg_azi,array_azi,'next');
                        %%%%horzcat(min_neg_azi,array_azi(neg_nn1_idx),array_azi(neg_nn2_idx))

                        max_pos_azi=max(radar_ant_array(:,1));
                        pos_nn1_idx=nearestpoint_app(app,max_pos_azi,array_azi,'next'); %%%%Use this one
                        %%%%%%horzcat(max_pos_azi,array_azi(pos_nn1_idx))

                        if neg_nn1_idx<pos_nn1_idx
                            error('p2p:Part0Pattern','Part 0: the antenna pattern for %s has its negative null after its positive null.',data_label1)
                        end
                        middle_piece=array_azi([pos_nn1_idx:1:neg_nn1_idx])';
                        middle_piece(:,2)=-1*min_ant_loss;
                        custom_antenna_pattern=vertcat(radar_ant_array,middle_piece,mod_neg_ant_array);
                    end
                    %%%%%%%%%%%%%%Plot and Save
                    if tf_plot_part0==1   %%%%%%%figures only when asked (Nick, 2026-12-21)
                        fig1=figure;
                        hold on;
                        plot(custom_antenna_pattern(:,1),custom_antenna_pattern(:,2),'-b')
                        xlabel('Azimuth [Degree]')
                        ylabel('Antenna Gain')
                        grid on;
                        filename1=strcat(data_label1,'_custom_ant_gain.png');
                        for retry_try=1:1:10   % bounded: an unattended server must not hang here
                            try
                                saveas(gcf,char(filename1))
                                break
                            catch retry_err
                                if retry_try==10
                                    rethrow(retry_err)
                                end
                                pause(0.1)
                            end
                        end
                        close(fig1)
                    end
                    for retry_try=1:1:10   % bounded: an unattended server must not hang here
                        try
                            save(strcat(data_label1,'_custom_antenna_pattern.mat'),'custom_antenna_pattern')
                            break
                        catch retry_err
                            if retry_try==10
                                rethrow(retry_err)
                            end
                            pause(1)
                        end
                    end

                    % 'Use the old ways'
                    % 'or just make a custom_antenna_pattern and feed it into the algorithm below'
                    % pause;
                    % % [azi_required_pathloss]=create_save_load_azi_required_pathloss_rev2(app,data_label1,ant_beamwidth,min_ant_loss,min_azimuth,max_azimuth,required_pathloss,array_dist_pl,sim_scale_factor);
                    % % [wider_keyhole]=create_save_load_wider_keyhole_rev2(app,data_label1,azi_required_pathloss,tf_clutter,min_azimuth,max_azimuth,ant_beamwidth,array_dist_pl,sim_scale_factor);
                end
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 327'))

                %%%%%%%%%%%%%%%%%%
                %'rx_ant_gain is in required pathloss, so need to normalize custom_antenna_pattern'
                %'the custom ant pattern is already shifted'
                %custom_antenna_pattern
                max_ant_gain=max(custom_antenna_pattern(:,2))
                norm_custom_antenna_pattern=custom_antenna_pattern;
                if matches(temp_str_ant_pattern,'itu_antenna_appendix8_annex3')
                    norm_custom_antenna_pattern(:,2)=custom_antenna_pattern(:,2);
                else
                    norm_custom_antenna_pattern(:,2)=custom_antenna_pattern(:,2)-max_ant_gain;
                end

                % figure;
                % hold on;
                % plot(norm_custom_antenna_pattern(:,1),norm_custom_antenna_pattern(:,2),'-b')
                % grid on;
                % pause(0.1)
                % 
                % required_pathloss


                %%%%%%%%%%%%%%Calculate the required pathloss for each azimuth step
                %%%%%%For 0-360 Degrees
                azi_required_pathloss=norm_custom_antenna_pattern;
                azi_required_pathloss(:,2)=required_pathloss+norm_custom_antenna_pattern(:,2);
                % norm_custom_antenna_pattern
                % required_pathloss
                % 'check'
                % pause;

                % figure;
                % hold on;
                % plot(azi_required_pathloss(:,1),azi_required_pathloss(:,2),'-b')
                % grid on;


                %%%%%%%%%%Rev13: reach on each azimuth (PLAN_sim_size.md). Mode 0 is rev12's factor method; mode 1 is the simulation limit.
                tf_table_reaches=max(array_dist_pl(:,2))>=max(azi_required_pathloss(:,2));   %%%%%%%loss column only (RT-18)
                if sizing_mode==0
                    if ~tf_table_reaches
                        error('p2p:ReachBound','%s: the Rev folder''s area-mode table tops out at %.1f dB, below the %.1f dB required; raise max_itm_dist_km.',data_label1,max(array_dist_pl(:,2)),max(azi_required_pathloss(:,2)))
                    end
                    nn_idx=nearestpoint_app(app,azi_required_pathloss(:,2),array_dist_pl(:,2),'next');
                    azi_required_pathloss(:,3)=array_dist_pl(nn_idx,1)*sim_scale_factor;
                else
                    if tf_table_reaches   %%%%%%%N_0 samples out to five times the area-mode reach
                        nn_idx=nearestpoint_app(app,azi_required_pathloss(:,2),array_dist_pl(:,2),'next');
                        n0_radius_km=5*max(array_dist_pl(nn_idx,1));
                    else
                        n0_radius_km=sim_inputs.max_itm_dist_km;
                    end
                    [bound_km,bound_info]=reach_bound_rev1(app,azi_required_pathloss,base_protection_pts,sim_inputs,n0_radius_km);
                    azi_required_pathloss(:,3)=bound_km;
                    reach_bound=bound_info;
                    reach_bound.azimuth_deg=azi_required_pathloss(:,1);
                    reach_bound.required_pathloss_db=azi_required_pathloss(:,2);
                    reach_bound.bound_km=bound_km;
                    reach_bound.n0_radius_km=n0_radius_km;
                    for save_try=1:1:10
                        try
                            save(strcat(data_label1,'_reach_bound.mat'),'reach_bound')
                            break
                        catch save_err
                            if save_try==10
                                rethrow(save_err)
                            end
                            pause(0.1)
                        end
                    end
                end
                %%%%%%%2026-12-22 (PLAN_sim_size.md): the site's grid spacing, set once before path loss from its largest
                %%%%%%%area-mode distance (the reach before sim_scale_factor), so a small zone gets enough points and no site
                %%%%%%%needs a second pass. Sites with an area-mode distance of 15 grid steps or more keep the run's spacing.
                if tf_table_reaches
                    nn_am=nearestpoint_app(app,azi_required_pathloss(:,2),array_dist_pl(:,2),'next');
                    site_d_max_km=max(array_dist_pl(nn_am,1));
                else
                    site_d_max_km=max(azi_required_pathloss(:,3));   %%%%%%%mode 1 past the table: the bound
                end
                %%%%%%%2026-12-23 (PLAN_post_run_analysis.md, O6): stop each azimuth at the free-space distance. After the
                %%%%%%%site's spacing is set, so the grid steps are the same with and without the cut
                if sim_inputs.tf_fspl_cut==1
                    azi_required_pathloss=part0_free_space_reach_rev1(azi_required_pathloss,FreqMHz,sim_inputs.fspl_allowance_db);
                end
                site_spacing=struct('spacing_km',p2p_site_grid_spacing_rev1(grid_spacing,site_d_max_km, ...
                    steps_per_distance=sim_inputs.steps_per_distance,min_spacing_km=sim_inputs.min_spacing_km), ...
                    'run_spacing_km',grid_spacing,'d_max_km',site_d_max_km, ...
                    'steps_per_distance',sim_inputs.steps_per_distance,'min_spacing_km',sim_inputs.min_spacing_km);
                disp_TextArea_PastText(app,['Part0 Grid Points: site spacing ',num2str(site_spacing.spacing_km),' km (run ',num2str(grid_spacing),' km)'])   %%%%%%%[] keeps the spaces strcat trims
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 361'))
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 361'))

                filename_azi_pathloss=strcat(data_label1,'_azi_required_pathloss.mat');
                for retry_try=1:1:10   % bounded: an unattended server must not hang here
                    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 362'))
                    try
                        %     %%%%%%%%%%%azi_required_pathloss
                        %%%%%%%%%1)Azimuth Degrees, 2) Pathloss, 3) Distance km for base_buffer
                        save(filename_azi_pathloss,'azi_required_pathloss')
                        disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 363'))
                        break
                    catch retry_err
                        disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 364'))
                        if retry_try==10
                            rethrow(retry_err)
                        end
                        pause(0.1)
                    end
                end
                    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 365'))
                 disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 386'))


                %%%For the custom antenna, don't downsample.
                %%%%%%%Just set the wider_keyhole=azi_required_pathloss;
                wider_keyhole=azi_required_pathloss;

                filename_wider_keyhole=strcat(data_label1,'_wider_keyhole.mat');
                for retry_try=1:1:10   % bounded: an unattended server must not hang here
                    try
                        save(filename_wider_keyhole,'wider_keyhole')
                        break
                    catch retry_err
                        if retry_try==10
                            rethrow(retry_err)
                        end
                        pause(0.1)
                    end
                end
                 disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 405'))

                %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%STEP 1: Create a buffer around the base
                disp_TextArea_PastText(app,strcat('Part0: base_buffer_azi_multi_rev4: Line 410'))
                [base_buffer]=base_buffer_azi_multi_rev5(app,wider_keyhole,data_label1,base_protection_pts,tf_plot_part0==1);   %%%%%%%Rev13: vectorized
                disp_TextArea_PastText(app,strcat('Part0: base_buffer_azi_multi_rev4: Line 412'))

                %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Step 2: Generate Grid Points
                %%%%%%%Rev11: one receive point gets radials anchored on the boresight (gs_azimuth); more than one gets the square grid
                col_gs_azimuth_idx=find(matches(data_header,'gs_azimuth'));
                if isempty(col_gs_azimuth_idx)
                    grid_gs_azimuth=[];
                else
                    grid_gs_azimuth=temp_single_cell_sim_data{col_gs_azimuth_idx};
                end
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 416'))
                [grid_points,grid_layout]=part0_grid_points_rev2(app,data_label1,wider_keyhole,base_protection_pts,site_spacing.spacing_km,base_buffer,base_polygon,tx_height_m,grid_gs_azimuth,main_beam_halfwidth_deg=sim_inputs.main_beam_halfwidth_deg);
                disp_TextArea_PastText(app,strcat('Part0 Grid Points (',grid_layout,'): Line 418'))

                [num_tx,~]=size(grid_points)
                sim_array_list_bs=horzcat(grid_points,NaN(num_tx,2));
                sim_array_list_bs(:,4)=bs_eirp_reductions;
                sim_array_list_bs(:,5)=1:1:num_tx;

                % % %      %%%%array_list_bs  %%%%%%%1) Lat, 2)Lon, 3)BS height, 4)BS EIRP Adjusted 5) Nick Unique ID for each sector, 6)NLCD: R==1/S==2/U==3, 7) Azimuth 8)BS EIRP Mitigation

                
                if site_spacing.spacing_km>=10 && tf_plot_part0==1

                    f10=figure;
                    geoscatter(grid_points(:,1),grid_points(:,2),5,'r','filled','DisplayName','Grid Points')
                    hold on;
                    geoplot(base_protection_pts(:,1),base_protection_pts(:,2),'xk','LineWidth',3,'DisplayName','Federal System')
                    geoplot(base_buffer(:,1),base_buffer(:,2),'-b','LineWidth',3,'DisplayName','Simulation Area')
                    grid on;
                    legend
                    title('Sim Area')
                    geobasemap landcover
                    pause(2)
                    filename1=strcat('Sim_Area_Grid','_',data_label1,'_',num2str(site_spacing.spacing_km),'km.png');
                    saveas(gcf,char(filename1))
                    close(f10)
                end
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 461'))

                for retry_try=1:1:10   % bounded: an unattended server must not hang here
                    try
                        save(strcat(data_label1,'_site_spacing.mat'),'site_spacing')   % before the grid file, which marks the step done
                        save(strcat(data_label1,'_sim_array_list_bs.mat'),'sim_array_list_bs')
                        break
                    catch retry_err
                        if retry_try==10
                            rethrow(retry_err)
                        end
                        pause(1)
                    end
                end
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 473'))

                %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
                %%%%%%%%%%Save
                for retry_try=1:1:10   % bounded: an unattended server must not hang here
                    try
                        comp_list=NaN(1);
                        save(complete_filename,'comp_list')
                        break
                    catch retry_err
                        if retry_try==10
                            rethrow(retry_err)
                        end
                        pause(0.1)
                    end
                end
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 489'))

                for retry_try=1:1:10   % bounded: an unattended server must not hang here
                    try
                        cd(rev_folder)
                        break
                    catch retry_err
                        if retry_try==10
                            rethrow(retry_err)
                        end
                        pause(0.1)
                    end
                end
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 502'))
                %%%%%%%%Update the cell_status
                %%%%[cell_status]=update_generic_status_cell_rev1(app,folder_names,sim_folder,cell_status_filename);
                %%%[~]=update_generic_status_cell_rev1_debug(app,create_folder_names,sim_folder,cell_status_filename);
                %%%%%%%%Update the cell_status
                tf_update_cell_status=1;
                tic;
                [~]=checkout_cell_status_rev1(app,checkout_filename,cell_status_filename,sim_folder,create_folder_names,tf_update_cell_status);
                toc;
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 511'))
                server_status_rev3(app, tf_server_status)
                disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 513'))
            end
            disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 515'))
        end
        multi_hWaitbarMsgQueue.send(0);
        disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 518'))
    end
    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 520'))
    try
        delete(multi_hWaitbarMsgQueue);
    end
    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 524'))
    try
        close(multi_hWaitbar);
    end
    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 528'))

    %%%%%%%%%%If we make it here, just mark all the cell_status as complete
    finish_cell_status_rev1(app,rev_folder,cell_status_filename)
    disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 532'))
end
disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 534'))
server_status_rev3(app, tf_server_status)
disp_TextArea_PastText(app,strcat('Part0 Grid Points: Line 536'))