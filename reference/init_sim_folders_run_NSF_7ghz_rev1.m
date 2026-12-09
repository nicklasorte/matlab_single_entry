clear;
clc;
close all force;
close all;
app=NaN(1);  %%%%%%%%%This is to allow for Matlab Application integration.
format shortG
top_start_clock=clock;
folder1='C:\Users\nlasorte\OneDrive - National Telecommunications and Information Administration\MATLAB2024\NSF Radio Astro Zones';
cd(folder1)
addpath(folder1)
addpath('C:\Users\nlasorte\OneDrive - National Telecommunications and Information Administration\MATLAB2024\Basic_Functions') %%%%%%%%This is another Github repo
addpath('C:\Users\nlasorte\OneDrive - National Telecommunications and Information Administration\MATLAB2024\General_Movelist')  %%%%%%%%This is another Github repo
addpath('C:\Users\nlasorte\OneDrive - National Telecommunications and Information Administration\MATLAB2024\General_Terrestrial_Pathloss')  %%%%%%%%This is another Github repo
addpath('C:\Users\nlasorte\OneDrive - National Telecommunications and Information Administration\MATLAB2024\Generic_Bugsplat') %%%%%%%%This is another Github repo
addpath('C:\Users\nlasorte\OneDrive - National Telecommunications and Information Administration\MATLAB2024\Census_Functions')
addpath('C:\Local Matlab Data\Local MAT Data') %%%%%%%One Drive Error with mat files
pause(0.1)


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%NSF Data
tf_repull_nsf_data=0%1%0%1
data_num=3

tf_pull_nsf_excel=0%1%0
num_xlsx=1;

cell_data_filename=strcat('NSF_RA_cell_sim_data',num2str(data_num),'.mat');
[var_exist]=persistent_var_exist_with_corruption(app,cell_data_filename);
if tf_repull_nsf_data==1
    var_exist=0;
end
if var_exist==2
    load(cell_data_filename,'cell_sim_data')
else

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Data Header
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    cell_data_header=cell(1,32);
    cell_data_header{1}='data_label1';
    cell_data_header{2}='latitude';
    cell_data_header{3}='longitude';
    cell_data_header{4}='rx_bw_mhz';
    cell_data_header{5}='rx_height';
    cell_data_header{6}='ant_hor_beamwidth';
    cell_data_header{7}='min_azimuth';
    cell_data_header{8}='max_azimuth';
    cell_data_header{9}='rx_ant_gain_mb';
    cell_data_header{10}='rx_nf';
    cell_data_header{11}='in_ratio';
    cell_data_header{12}='min_ant_loss';
    cell_data_header{13}='fdr_dB';
    cell_data_header{14}='dpa_threshold';
    cell_data_header{15}='required_pathloss';
    cell_data_header{16}='base_protection_pts';
    cell_data_header{17}='base_polygon';
    cell_data_header{18}='gmf_num';
    cell_data_header{19}='rx_lat';
    cell_data_header{20}='rx_lon';
    cell_data_header{21}='base_polyshape';
    cell_data_header{22}='ant_diamter_m';
    cell_data_header{23}='Sat_ID';
    cell_data_header{24}='Noise_TempK';
    cell_data_header{25}='Ground_Elevation_m';
    cell_data_header{26}='Antenna_Pattern_Str';
    cell_data_header{27}='rx_if_bw_mhz';
    cell_data_header{28}='array_ant_pattern';  %%%Change this to tf_custom_ant_pattern
    cell_data_header{29}='TF_Custom_Ant_Pattern';
    cell_data_header{30}='X_POL_dB';
    cell_data_header{31}='gs_azimuth';
    cell_data_header{32}='gs_elevation';





    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Load NSF NGVLA Spiral Core
    excel_filename1='ngvla-revD_spiral_core.xlsx';
    mat_filename1=strcat('cell_ngvla_spiral_core_',num2str(num_xlsx),'.mat');
    tic;
    [cell_ngvla_spiral_core]=load_full_excel_rev1(app,mat_filename1,excel_filename1,tf_pull_nsf_excel);
    toc;
    if tf_pull_nsf_excel==1
        cell_ngvla_spiral_core
        array_ngvla_latlon=cell2mat(cell_ngvla_spiral_core(:,[1,2]));

        f1=figure;
        geoplot(array_ngvla_latlon(:,1),array_ngvla_latlon(:,2),'xb','Linewidth',2)
        hold on;
        %geoscatter(array_ngvla_latlon(:,1),array_ngvla_latlon(:,2),20,'filled')
        title('ngVLA')
        geobasemap streets-light%landcover
        f1.Position = [100 100 1200 900];
        pause(1)
        filename1=strcat('ngVLA.png');
        retry_save=1;
        while(retry_save==1)
            try
                saveas(gcf,char(filename1))
                pause(0.1);
                retry_save=0;
            catch
                retry_save=1;
                pause(0.1)
            end
        end
        pause(0.1)
        close(f1)
    end


    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Load NSF Nevada DSA-2000
    excel_filename2='NSF_DSA-2000.xlsx';
    mat_filename2=strcat('cell_NSF_DSA2000_',num2str(num_xlsx),'.mat');
    tic;
    [cell_NSF_DSA2000]=load_full_excel_rev1(app,mat_filename2,excel_filename2,tf_pull_nsf_excel);
    toc;
    if tf_pull_nsf_excel==1
        cell_NSF_DSA2000
        array_dsa_latlon=cell2mat(cell_NSF_DSA2000(2:end,[2,3]));

        f1=figure;
        geoplot(array_dsa_latlon(:,1),array_dsa_latlon(:,2),'or','Linewidth',2)
        hold on;
        geoplot(36.175,-115.12,'ow','LineWidth',0.01)%%%%%%%%Add Las Vegas to the Plot: 36.138662, -115.194428
        title('DSA-2000')
        filename1=strcat('DSA-2000.png');
        geobasemap streets-light%landcover
        f1.Position = [100 100 1200 900];
        pause(1)
        retry_save=1;
        while(retry_save==1)
            try
                saveas(gcf,char(filename1))
                pause(0.1);
                retry_save=0;
            catch
                retry_save=1;
                pause(0.1)
            end
        end
        pause(0.1)
        close(f1)
    end


    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Load NSF VLA
    excel_filename3='VLA_LatLon.xlsx';
    mat_filename3=strcat('array_VLA_latlon_',num2str(num_xlsx),'.mat');
    tic;
    [cell_VLA]=load_full_excel_rev1(app,mat_filename3,excel_filename3,tf_pull_nsf_excel);
    toc;
    %%%%%%Convert to decimal degree
    cell_temp_lat=cell_VLA(2:end,1);
    cell_temp_lon=cell_VLA(2:end,2);
    temp_height=cell2mat(cell_VLA(2:end,3));
    num_pts=length(cell_temp_lat);
    array_VLA_latlon_height=NaN(num_pts,3);
    for i=1:1:num_pts
        temp_lat=cell_temp_lat{i};
        temp_lat_split=str2double(strsplit(temp_lat,'.'));
        temp_lat_split(3)=temp_lat_split(3)+temp_lat_split(4)/10;
        temp_lon=cell_temp_lon{i};
        temp_lon_split=str2double(strsplit(temp_lon,'.'));
        temp_lon_split(3)=temp_lon_split(3)+temp_lon_split(4)/10;

        lat_deg=dms2degrees(temp_lat_split(1:3));
        lon_deg=dms2degrees(temp_lon_split(1:3));
        array_VLA_latlon_height(i,:)=horzcat(lat_deg,lon_deg,temp_height(i));

    end
    %%%%%%%%%%Create 9 Points
    vla_center=horzcat(34.079078, -107.618373);
    vla_leg1=horzcat(33.972877, -107.806702);
    vla_leg2=horzcat(34.248824, -107.636171);
    vla_leg3=horzcat(33.999819, -107.411767);
    [lattrk1,lontrk1]=track2(vla_center(1),vla_center(2),vla_leg1(1),vla_leg1(2),[],[],9);
    [lattrk2,lontrk2]=track2(vla_center(1),vla_center(2),vla_leg2(1),vla_leg2(2),[],[],9);
    [lattrk3,lontrk3]=track2(vla_center(1),vla_center(2),vla_leg3(1),vla_leg3(2),[],[],9);
    array_VLA_latlon=vertcat(horzcat(lattrk1,lontrk1),horzcat(lattrk2(2:end),lontrk2(2:end)),horzcat(lattrk3(2:end),lontrk3(2:end)));
    array_VLA_latlon(:,3)=30;

    if tf_pull_nsf_excel==1
        f1=figure;
        geoplot(array_VLA_latlon(:,1),array_VLA_latlon(:,2),'gv','Linewidth',2)
        hold on;
        title('VLA')
        filename1=strcat('VLA.png');
        geobasemap streets-light%landcover
        f1.Position = [100 100 1200 900];
        pause(1)
        retry_save=1;
        while(retry_save==1)
            try
                saveas(gcf,char(filename1))
                pause(0.1);
                retry_save=0;
            catch
                retry_save=1;
                pause(0.1)
            end
        end
        pause(0.1)
        close(f1)

        %%%%%%%%%%%%
        f1=figure;
        array_ngvla_latlon=cell2mat(cell_ngvla_spiral_core(:,[1,2]));
        geoplot(array_ngvla_latlon(:,1),array_ngvla_latlon(:,2),'xb','Linewidth',2)
        hold on;
        geoplot(array_VLA_latlon(:,1),array_VLA_latlon(:,2),'gv','Linewidth',2)
        title('VLA and ngVLA')
        filename1=strcat('VLA_ngVLA.png');
        geobasemap streets-light%landcover
        f1.Position = [100 100 1200 900];
        pause(1)
        retry_save=1;
        while(retry_save==1)
            try
                saveas(gcf,char(filename1))
                pause(0.1);
                retry_save=0;
            catch
                retry_save=1;
                pause(0.1)
            end
        end
        pause(0.1)
        close(f1)
    end



    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Load NSF VLBA
    excel_filename4='NSF_VLBA.xlsx';
    mat_filename4=strcat('cell_NSF_VLBA_',num2str(num_xlsx),'.mat');
    tic;
    [cell_NSF_VLBA]=load_full_excel_rev1(app,mat_filename4,excel_filename4,tf_pull_nsf_excel);
    toc;
    cell_NSF_VLBA
    if tf_pull_nsf_excel==1
        array_vlba_latlon=cell2mat(cell_NSF_VLBA(:,[2,3]));

        f1=figure;
        geoplot(array_vlba_latlon(:,1),array_vlba_latlon(:,2),'or','Linewidth',2)
        hold on;
        title('VLBA')
        filename1=strcat('VLBA.png');
        geobasemap streets-light%landcover
        f1.Position = [100 100 1200 900];
        pause(1)
        retry_save=1;
        while(retry_save==1)
            try
                saveas(gcf,char(filename1))
                pause(0.1);
                retry_save=0;
            catch
                retry_save=1;
                pause(0.1)
            end
        end
        pause(0.1)
        close(f1)
    end


    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Load Other NSF Locations
    excel_filename5='nsf_locations.xlsx'
    mat_filename5=strcat('cell_other_nsf_',num2str(num_xlsx),'.mat');
    tic;
    [cell_other_nsf]=load_full_excel_rev1(app,mat_filename5,excel_filename5,tf_pull_nsf_excel);
    toc;
    cell_other_nsf

    cell_nsf_vla_ng=cell(2,2);
    cell_nsf_vla_ng{1,1}='ngVLA';
    cell_nsf_vla_ng{1,2}=cell2mat(cell_ngvla_spiral_core);
    cell_nsf_vla_ng{2,1}='VLA';
    cell_nsf_vla_ng{2,2}=array_VLA_latlon;

    cell_VLBA=cell_NSF_VLBA(:,1);
    for i=1:1:length(cell_VLBA)
        cell_VLBA{i,2}=cell2mat(cell_NSF_VLBA(i,[2:4]));
    end
    cell_VLBA

    cell_DSA=cell_NSF_DSA2000([2:end],1);
    for i=1:1:length(cell_DSA)
        cell_DSA{i,2}=cell2mat(cell_NSF_DSA2000(i+1,[2:4]));
    end
    cell_DSA

    cell_vgos=cell_other_nsf([3:end],1);
    for i=1:1:length(cell_vgos)
        cell_vgos{i,2}=cell2mat(cell_other_nsf(i+2,[2:4]));
    end
    cell_vgos


    cell_nrqz=cell(1,2);
    cell_nrqz{1,1}='NRQZ';
    cell_nrqz{1,2}=cell2mat(cell_other_nsf([1:2],[2:4]));
    

    cell_nsf_group_data=vertcat(cell_nrqz,cell_vgos,cell_DSA,cell_VLBA,cell_nsf_vla_ng)
    cell_example_data=cell_nsf_group_data(:,1);
    cell_example_data(:,32)=cell(1,1);
    cell_example_data(:,16)=cell_nsf_group_data(:,2);
    [num_rows,~]=size(cell_nsf_group_data);
    for i=1:1:num_rows
        temp_latlonh=cell_nsf_group_data{i,2};
        cell_example_data{i,17}=temp_latlonh(:,[1,2]);
    end
    cell_example_data(:,7)=num2cell(0);
    cell_example_data(:,8)=num2cell(360);
    cell_example_data(:,6)=num2cell(360);
    cell_example_data(:,12)=num2cell(0);
    cell_example_data(:,29)=num2cell(0);


    cell_sim_data=vertcat(cell_data_header,cell_example_data)

    cell_sim_data(1:2,:)'
    tic;
    save(cell_data_filename,'cell_sim_data')
    toc;
end
cell_sim_data(1:2,:)'



%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Test Simulation
rev=1003; %%%%%%
cell_sim_data([2:end],14)=num2cell(-111);  %%%%%%%%-111dBm/50mhz
grid_spacing=5;  %%%%km:
sample_spacing_km=5;
bs_eirp=51.75%%%% %%%%%EIRP [dBm/50MHz] 
bs_bw_mhz=10; %%%%%%100 MHz channels for base station
sim_scale_factor=3%2; %%%%%%%%%%The scaling Factor for the simulation area. 1.1 is a 10% increase in distance post ITM
max_itm_dist_km=400; %%%%%It just makes it easy if we have a max number
mitigation_dB=0:40:40%60;  %%%%%%%%% in dB%%%%% Beam Muting or PRB Blanking (or any other mitigation mechanism):  30 dB reduction %%%%%%%%%%%%Consider have this be an array, 3dB step size, to get a more granular insight into how each 3dB mitigation reduces the coordination zone.
reliability=50%
Tpol=1; %%%polarization for ITM
FreqMHz=7125; 
confidence=50;
tx_height_m=25%NaN(1,1); %%%%If NaN, then keep the normal heights: base_station_height
tf_clutter=0;%1;  %%%%%%This if for P2108.
sim_idx=find(contains(cell_sim_data(:,1),'OwensValleyCA'))
cell_sim_data=cell_sim_data(vertcat(1,sim_idx),:);  %%%%%%Sim Locations
sim_folder1='C:\Local Matlab Data\7GHz NSF RA Test Sims'
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%


 'later: make the RA threshold a function of frequency and the input table'





%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%



%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%Create a Rev Folder
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
cd(sim_folder1);
pause(0.1)
tempfolder=strcat('Rev',num2str(rev));
[status,msg,msgID]=mkdir(tempfolder);
rev_folder=fullfile(sim_folder1,tempfolder);
cd(rev_folder)
pause(0.1)


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%Base Station EIRP Data
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
norm_aas_zero_elevation_data=zeros(361,4);
norm_aas_zero_elevation_data(:,1)=-180:1:180;
%%%%1) Azimuth -180~~180
%%%2) Rural
%%%3) Suburban
%%%4) Urban
%%%%AAS Reduction in Gain to Max Gain (0dB is 0dB reduction, which equates to the make antenna gain of 25dB)
%%%%Need to normalize to zero after the "downtilt reductions" are calculated
%%%%To simplify the data, this is gain at the horizon. 50th Percentile
'Might need to pull the EIRP mask if we want to do a different percentile'
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
bs_down_tilt_reduction=0;
bs_eirp_reductions=(bs_eirp-bs_down_tilt_reduction)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%



%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Saving the simulation files in a folder for the option to run from a server
'First save . . .' %%%%%24 seconds on Z drive
tic;
save('grid_spacing.mat','grid_spacing')
save('reliability.mat','reliability')
save('confidence.mat','confidence')
save('FreqMHz.mat','FreqMHz')
save('Tpol.mat','Tpol')
save('norm_aas_zero_elevation_data.mat','norm_aas_zero_elevation_data')
save('tf_clutter.mat','tf_clutter')
save('mitigation_dB.mat','mitigation_dB')
save('tx_height_m.mat','tx_height_m')
save('bs_eirp_reductions.mat','bs_eirp_reductions')
save('sim_scale_factor.mat','sim_scale_factor')
toc;


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Should probably pull this out of the loop so we don't have to do it 4,000 times
%%%%%%%%%%Find the ITM Area Pathloss for the distance array
tic;
max_rx_height=50%max(cell2mat(cell_sim_data(:,5)))
[array_dist_pl]=itm_area_dist_array_sea_rev2(app,reliability,tx_height_m,max_rx_height,max_itm_dist_km,FreqMHz);
toc;
tic;
save(strcat('Rev',num2str(rev),'_array_dist_pl.mat'),'array_dist_pl')
toc;
%%%'save the array_dist_pl as the server will use this to create the azi array'

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%First loop does all the calculation for the 15 columns, then just saves the cell_sim_data for the server to make the folders
%%%%%%%%%For Loop the Locations

cell_data_header=cell_sim_data(1,:);
col_data_label_idx=find(matches(cell_data_header,'data_label1'));
col_dpa_threshold_idx=find(matches(cell_data_header,'dpa_threshold'));
col_req_path_idx=find(matches(cell_data_header,'required_pathloss'));

[num_locations,~]=size(cell_sim_data);
table([1:num_locations]',cell_sim_data(:,1))
tic;
for base_idx=2:1:num_locations
    temp_single_cell_sim_data=cell_sim_data(base_idx,:);
    data_label1=temp_single_cell_sim_data{col_data_label_idx};
    data_label1=data_label1(find(~isspace(data_label1)));  %%%%%%%%%%Remove the White Spaces
    cell_sim_data{base_idx,col_data_label_idx}=data_label1;
    dpa_threshold=temp_single_cell_sim_data{col_dpa_threshold_idx};
    required_pathloss=ceil(bs_eirp_reductions-dpa_threshold); %%%%%%%%%%%%%%%%%Round up
    cell_sim_data{base_idx,col_req_path_idx}=required_pathloss;
    strcat(num2str(base_idx/num_locations*100),'%')
end
toc;  %%%%%%%%%%%Very quick.


cd(rev_folder)
pause(0.1)
cell_sim_data
cell_sim_data(1:2,:)'
'Last save . . .'
tic;
save('cell_sim_data.mat','cell_sim_data')
toc;






%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Now running the simulation
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
tf_server_status=0;
parallel_flag=0%1%0;
[workers,parallel_flag]=check_parallel_toolbox(app,parallel_flag)
workers=2
tf_recalculate=0
tf_rescrap_rev_data=1
tf_print_excel=1%0%1
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%wrapper_bugsplat_merge_folders_geoplot_pea_rev14(app,rev_folder,parallel_flag,workers,tf_server_status,tf_recalculate,tf_rescrap_rev_data)
wrapper_bugsplat_merge_folders_geoplot_pea2023_rev16(app,rev_folder,parallel_flag,workers,tf_server_status,tf_recalculate,tf_rescrap_rev_data)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%




end_clock=clock;
total_clock=end_clock-top_start_clock;
total_seconds=total_clock(6)+total_clock(5)*60+total_clock(4)*3600+total_clock(3)*86400;
total_mins=total_seconds/60;
total_hours=total_mins/60;
if total_hours>1
    strcat('Total Hours:',num2str(total_hours))
elseif total_mins>1
    strcat('Total Minutes:',num2str(total_mins))
else
    strcat('Total Seconds:',num2str(total_seconds))
end
cd(folder1)
'Done'

rev_folder









