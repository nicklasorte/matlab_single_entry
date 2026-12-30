%INIT_7GHZ_P2P_STARTER_REV1 Run the entire 7 GHz P2P pipeline from one Excel workbook.
%   1. Put this file and your links workbook in one folder. Use a drive with
%      plenty of space: the code, the census shapes, the terrain tiles, and
%      the results all go in this folder.
%   2. Set the inputs below. As they are, it runs one made-up link, which
%      takes about 15 minutes the first time.
%   3. Press Run.
%
%   It downloads run_7ghz_p2p_rev1.m from GitHub, and that function
%   downloads the rest of the code, checks the workbook, and runs:
%     Parts 0 to 2   grid, path loss, and the zone around each receiver
%     Step 5         people, urban areas, and PEAs in the zones
%     KML files      the zones, for a map
%     Part 4         the links to move to clear each urban area and PEA
%     Part 5         plots: stacked zones, and front and back distances
%     Part 6         blocked and free 5G channels, with plots
%     Part 7         Excel workbooks of the links over each PEA, urban area,
%                    and census tract, by boundary, and two maps.
%                    links_by_area.xlsx is the one for people to read
%   The results are in runs\Rev<rev_number> and in the folders beside it that
%   start with the same name, and in the variable result. The total time is
%   printed at the end, after a list of every Excel file and plot. Keep the
%   results private.
%
%   To continue a run that stopped, press Run again with the same inputs.
%   The study inputs below are the 7125-7400 MHz study's. For the few settings
%   that aren't here, see run_7ghz_p2p_rev1.
%
%   Needs MATLAB R2025b, Mapping Toolbox, and Statistics and Machine Learning
%   Toolbox. No GitHub account and no Git are needed.
%
%   DRAFT//PRE-DECISIONAL.

clear;
clc;
close all force;
format shortG
top_start_clock=datetime('now');
disp(strcat('Start Time:',string(top_start_clock)))
folder1=fileparts(mfilename('fullpath'));   %%%%%%%%The folder that holds this file
cd(folder1)
addpath(folder1)

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Inputs: the run
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
excel_file='example.xlsx';   %%%%%%%%The links workbook, in this folder. 'example.xlsx' makes one made-up link
rev_number=1;                %%%%%%%%The results go in runs\Rev<rev_number>. Use a new number for a new workbook or new inputs
stop_after='part7';          %%%%%%%%'part7' the entire pipeline, or 'part2' to stop after the zones
check_only=false;            %%%%%%%%true: check the workbook, build the Rev folder, and stop
locations='all';             %%%%%%%%'all', or receivers to run, for example {'EXAMPLE1_A','EXAMPLE1_B'}
workers=0;                   %%%%%%%%Parallel workers. 0 for none. More than 0 needs Parallel Computing Toolbox
terrain_folder=fullfile(folder1,'terrain');   %%%%%%%%The terrain tiles are downloaded here
code_folder=fullfile(folder1,'code');         %%%%%%%%The code and the census shapes are downloaded here

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Inputs: the base stations
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
tx_bw_mhz=275;               %%%%%%%%Base station bandwidth, MHz: all of 7125-7400 MHz
tx_center_mhz=7262.5;        %%%%%%%%Center of the base station band, MHz
tx_eirp_dbm_mhz=42.5;        %%%%%%%%Base station EIRP, dBm/MHz
cond_pwr_dbm=37.5+10*log10(tx_bw_mhz/100);          %%%%%%%%Conducted power, dBm: 37.5 dBm for each 100 MHz
oobe_seg=[7400 7420 -13; 7420 7440 -30; 7430 Inf -40];   %%%%%%%%Out-of-band limits: from MHz, to MHz, dBm/MHz
tx_height_m=25;              %%%%%%%%Antenna height, m
mitigation_dB=0;             %%%%%%%%Power reduction, dB, or several, for example [0 10]

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Inputs: the P2P receivers
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
in_ratio_db=-10;             %%%%%%%%I/N limit, dB
noise_temp_k=293;            %%%%%%%%System noise temperature, K
x_pol_db=2;                  %%%%%%%%Polarization loss, dB
antenna_pattern='itu_antenna_f1245';   %%%%%%%%Antenna pattern off the main beam
max_rx_freq_mhz=7450;        %%%%%%%%A receiver that only listens above this isn't run
freq_rule='lowest_fdr';      %%%%%%%%For a receiver with several frequencies: 'lowest_fdr', the worst case, or 'first'

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Inputs: path loss (ITM with terrain)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
FreqMHz=7125;                %%%%%%%%Path loss frequency, MHz
reliability=50;              %%%%%%%%Percent, or several, for example [10 50]
confidence=50;               %%%%%%%%Percent
Tpol=1;                      %%%%%%%%1 vertical, 0 horizontal
tf_clutter=0;                %%%%%%%%1 adds ITU-R P.2108 clutter loss
grid_spacing=1;              %%%%%%%%km between simulation points
sim_scale_factor=7;          %%%%%%%%Size of the area to simulate, as a multiple of the first estimate
max_itm_dist_km=500;         %%%%%%%%Longest path, km
if strcmp(excel_file,'example.xlsx')
    grid_spacing=20;         %%%%%%%%Coarse, so that the example is quick
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Inputs: the lists (parts 4 to 7)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
zone_type='radial';          %%%%%%%%The zones that the lists use: 'radial', 'radial_unfilled', or 'convex'
part6_channels_mhz=25;       %%%%%%%%5G channel size, MHz, or several, for example [25 50 100]
part6_step_mhz=25;           %%%%%%%%License block, MHz: wider channels start at every block
part6_range_mhz=[7125 7225]; %%%%%%%%Count the PEAs with all of this range free, MHz

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Check the inputs
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if ~ismember(stop_after,{'part2','part7'})
    error('p2pStart:Inputs','stop_after must be ''part2'' or ''part7''.')
end
workbook=fullfile(folder1,excel_file);
if ~isfile(workbook)
    if ~strcmp(excel_file,'example.xlsx')
        error('p2pStart:Workbook','Can''t find %s. Put it in the same folder as this file.',workbook)
    end
    make_example_workbook(workbook)
end
if ~isfolder(terrain_folder)
    mkdir(terrain_folder)
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Download the function
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
run_file=fullfile(folder1,'run_7ghz_p2p_rev1.m');
run_url='https://raw.githubusercontent.com/nicklasorte/matlab_single_entry/main/run_7ghz_p2p_rev1.m';
try
    websave([run_file '.txt'],run_url);   %%%%%%%%Under another name first, so that a failed download can't replace a good copy
    movefile([run_file '.txt'],run_file,'f');
    clear run_7ghz_p2p_rev1
    rehash
catch download_error
    if ~isfile(run_file)
        error('p2pStart:Download','Can''t download %s: %s',run_url,download_error.message)
    end
    warning('p2pStart:Offline','Can''t download the newest run_7ghz_p2p_rev1.m, so this uses the copy in this folder.')
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Now running the simulation
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
study_inputs=struct('tx_bw_mhz',tx_bw_mhz,'tx_center_mhz',tx_center_mhz,'tx_eirp_dbm_mhz',tx_eirp_dbm_mhz,'cond_pwr_dbm',cond_pwr_dbm, ...
    'oobe_seg',oobe_seg,'tx_height_m',tx_height_m,'mitigation_dB',mitigation_dB, ...
    'in_ratio_db',in_ratio_db,'noise_temp_k',noise_temp_k,'x_pol_db',x_pol_db,'antenna_pattern',string(antenna_pattern), ...
    'max_rx_freq_mhz',max_rx_freq_mhz,'freq_rule',string(freq_rule), ...
    'FreqMHz',FreqMHz,'reliability',reliability,'confidence',confidence,'Tpol',Tpol,'tf_clutter',tf_clutter, ...
    'grid_spacing',grid_spacing,'sim_scale_factor',sim_scale_factor,'max_itm_dist_km',max_itm_dist_km);
cell_settings={'workbook',workbook,'rev_folder',fullfile(folder1,'runs',strcat('Rev',num2str(rev_number))), ...
    'code_folder',code_folder,'terrain_folder',terrain_folder,'locations',string(locations),'workers',workers, ...
    'cell_sim_data',study_inputs};
if strcmp(stop_after,'part7')
    cell_settings=[cell_settings,{ ...
        'step5_zone_type',zone_type,'step5_reliability',reliability,'step5_mitigation_dB',mitigation_dB, ...
        'kml_reliability',reliability,'kml_mitigation_dB',mitigation_dB, ...
        'part4_zone_type',zone_type,'part4_reliability',reliability,'part4_mitigation_dB',mitigation_dB, ...
        'tf_part5',true, ...
        'part6_reliability',reliability,'part6_mitigation_dB',mitigation_dB, ...
        'part6_channels_mhz',part6_channels_mhz,'part6_step_mhz',part6_step_mhz,'part6_range_mhz',part6_range_mhz, ...
        'part7_zone_type',zone_type,'part7_reliability',reliability,'part7_mitigation_dB',mitigation_dB, ...
        'part7_tract_test',"boundary"}];   %%%%%%%%PEAs, urban areas, and tracts all count by boundary
end
if check_only
    cell_settings=[cell_settings,{'stop_after','rev_folder'}];
end
result=run_7ghz_p2p_rev1(cell_settings{:});

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Results and the total time
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
disp(result.summary)
failed_parts=result.notes(contains(result.notes,'failed'));   %%%%%%%%A part that fails doesn't stop the others
if ~isempty(failed_parts)
    disp(failed_parts)
end
disp(strcat('Status:',result.status,'. Results:',result.rev_folder))
if strcmp(stop_after,'part7') && ~check_only
    excel_list=dir(strcat(result.rev_folder,'_part*',filesep,'**',filesep,'*.xlsx'));
    plot_list=dir(strcat(result.rev_folder,'_part*',filesep,'**',filesep,'*.png'));
    disp(strcat('Excel files:',num2str(numel(excel_list)),'. Plots:',num2str(numel(plot_list))))
    disp(string(fullfile({excel_list.folder},{excel_list.name})).')
    disp(string(fullfile({plot_list.folder},{plot_list.name})).')
    if ~any(strcmp({excel_list.name},'links_by_area.xlsx')) || isempty(plot_list)
        warning('p2pStart:Missing','The Excel file links_by_area.xlsx or the plots are missing. See the notes above.')
    end
end
end_clock=datetime('now');
total_seconds=seconds(end_clock-top_start_clock);
disp(strcat('Stop Time:',string(end_clock)))
if total_seconds>3600
    disp(strcat('Total Hours:',num2str(total_seconds/3600)))
elseif total_seconds>60
    disp(strcat('Total Minutes:',num2str(total_seconds/60)))
else
    disp(strcat('Total Seconds:',num2str(total_seconds)))
end
disp('Done')

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%The made-up example
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function make_example_workbook(file)
% One made-up link in Kansas, with the columns that the pipeline reads
cell_link={'Study LINK ID','EXAMPLE1'; 'A_SITE_Serial Number','XX 000001'; 'B_SITE_Serial Number','XX 000002'; ...
    'A_LAT_WGS84',38.5; 'A_LON_WGS84',-98.5; 'B_LAT_WGS84',38.9; 'B_LON_WGS84',-98.1; ...   %%%%%%%%Degrees
    'A_RAD_BW',30; 'B_RAD_BW',30; 'A_Original Freq1',7150; 'B_Original Freq1',7300; ...      %%%%%%%%MHz
    'A_ANT_GAIN',40.8; 'B_ANT_GAIN',40.8; 'A_ANT_DIA',1.8; 'B_ANT_DIA',1.8; ...              %%%%%%%%dBi, m
    'A_ANT_HT',30; 'B_ANT_HT',30; 'A_ANT_3DBBW',1.5; 'B_ANT_3DBBW',1.5; ...                  %%%%%%%%m, degrees
    'A_SITE_GND_HT',400; 'B_SITE_GND_HT',400}.';                                            %%%%%%%%m
writecell(cell_link,file,'Sheet','Revised Table for FCC');
end
