function [sites, skipped] = p2p_receive_sites_rev3(app, links, opts)
%P2P_RECEIVE_SITES_REV3 One receive site per link end, in cell_sim_data column names.
%   [sites, skipped] = P2P_RECEIVE_SITES_REV3(app, links) turns the links
%   table from read_p2p_links_rev1 into one row per receive site. Each link
%   is frequency-division duplex, so it has two receivers:
%     - <Study LINK ID>_A: the receiver at site A. It listens on
%       B_Original Freq1 (site B's transmit frequency) and points at site B.
%     - <Study LINK ID>_B: the receiver at site B. It listens on
%       A_Original Freq1 and points at site A.
%   All A sites come first, then all B sites, each in workbook order.
%
%   sites has the cell_sim_data column names that a P2P link fills, so
%   build_cell_sim_data_rev1 takes it as is:
%     data_label1, latitude, longitude, rx_height, rx_ant_gain_mb,
%     ant_diamter_m, ant_hor_beamwidth, Ground_Elevation_m, rx_bw_mhz,
%     rx_if_bw_mhz, gs_azimuth, freq_mhz, workbook_row
%   and these P2P columns, which build_cell_sim_data_rev1 appends after
%   the standard columns:
%     study_link_id, link_site (A or B), rx_freq_mhz, far_lat, far_lon
%   and, new in rev2, ant_manufacturer and ant_model (text) from the
%   receive end's _ANT_MF and _ANT_MODEL columns, blank when the workbook
%   doesn't have them (PLAN_antenna_backlobe.md, RP-02).
%   freq_mhz and rx_freq_mhz are the receive frequency (the far end's
%   original transmit frequency). It sets fdr_dB; p2p_cell_sim_data_rev1
%   keeps it as gmf_freq_mhz, the current assignment. ITM and the antenna
%   use the run's FreqMHz.
%   New in rev3: rx_freq_all_mhz, four columns, every frequency the site
%   receives: the far end's Original Freq1 to Freq4, NaN where the workbook
%   has a blank, a 0, or no such column. The workbook lists transmit
%   frequencies, and a link can have two at each end (Nick, 2026-12-22).
%   freq_mhz is Original Freq1, or the first later frequency when Freq1 is
%   blank. Option freq_rule = "first" (default "lowest_fdr") leaves such a
%   site out, as rev2 does.
%   Option max_rx_freq_mhz (default Inf: no limit; p2p_cell_sim_data_rev1
%   passes 7450): receive frequencies above it are blanked before anything
%   else, so a site runs on its frequencies at or below the limit and a site
%   with none is left out (Nick, 2026-12-23). rx_freq_all_mhz then lists
%   only the frequencies that are kept.
%   gs_azimuth is the geodesic bearing (WGS84) from the site to the other
%   end of the link, in degrees clockwise from north, 0 to 360.
%
%   A site that can't be computed is left out of sites and listed in
%   skipped (data_label1, study_link_id, link_site, workbook_row, reason):
%     "no antenna data"       gain, diameter, or antenna height missing
%     "no receive frequency"  the other end has no transmit frequency (with
%                            freq_rule "first": its Original Freq1 is missing or 0)
%     "receive frequency above <limit> MHz"  every receive frequency (with
%                            freq_rule "first": Original Freq1) is above
%                            max_rx_freq_mhz
%   with one warning, p2p:SitesSkipped. Sites that use a later frequency
%   because Original Freq1 is blank or above the limit are counted in the warning
%   p2p:LaterFrequencyUsed.
%
%   Built-ins: azimuth, wgs84Ellipsoid (Mapping Toolbox).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    links table
    opts.freq_rule (1, 1) string {mustBeMember(opts.freq_rule, ["lowest_fdr", "first"])} = "lowest_fdr"
    opts.max_rx_freq_mhz (1, 1) double {mustBePositive} = Inf
end

ell = wgs84Ellipsoid("m");
ids = string(links.("Study LINK ID"));
% ASSUMPTION: each link is frequency-division duplex, so both ends receive, each on the frequency of
% the other end
parts = cell(2, 1);
ends = ["A", "B"; "B", "A"];   % receive site, far site
for k = 1:2
    s = ends(k, 1);
    o = ends(k, 2);
    lat = links.(s + "_LAT_WGS84");
    lon = links.(s + "_LON_WGS84");
    far_lat = links.(o + "_LAT_WGS84");
    far_lon = links.(o + "_LON_WGS84");
    t = table();
    t.data_label1 = ids + "_" + s;
    t.study_link_id = ids;
    t.link_site = repmat(s, height(links), 1);
    t.latitude = lat;
    t.longitude = lon;
    t.rx_height = links.(s + "_ANT_HT");
    t.rx_ant_gain_mb = links.(s + "_ANT_GAIN");
    t.ant_diamter_m = links.(s + "_ANT_DIA");
    t.ant_hor_beamwidth = links.(s + "_ANT_3DBBW");
    t.Ground_Elevation_m = links.(s + "_SITE_GND_HT");
    t.rx_bw_mhz = links.(s + "_RAD_BW");
    % ASSUMPTION: the radio bandwidth in the workbook is also the receiver IF bandwidth (MHz)
    t.rx_if_bw_mhz = links.(s + "_RAD_BW");
    t.rx_freq_mhz = links.(o + "_Original Freq1");   % the far end transmits on it
    t.freq_mhz = t.rx_freq_mhz;
    % EQ: main beam azimuth (deg from north) = the WGS84 bearing to the far end, not the azimuth in the
    % workbook
    t.gs_azimuth = mod(azimuth(lat, lon, far_lat, far_lon, ell), 360);
    t.far_lat = far_lat;
    t.far_lon = far_lon;
    t.workbook_row = links.workbook_row;
    t.ant_manufacturer = optional_text(links, s + "_ANT_MF");   % rev2: the receive end's antenna (PLAN_antenna_backlobe.md)
    t.ant_model = optional_text(links, s + "_ANT_MODEL");
    f = NaN(height(links), 4);
    for c = 1:4                    % Original Freq1 to Freq4 of the far end
        name = o + "_Original Freq" + c;
        if ismember(name, string(links.Properties.VariableNames))
            f(:, c) = links.(name);
        end
    end
    f(~isfinite(f) | f <= 0) = NaN;
    t.rx_freq_all_mhz = f;
    parts{k} = t;
end
sites = vertcat(parts{:});

% Receive frequencies above the limit don't count (Nick, 2026-12-23)
above = sites.rx_freq_all_mhz > opts.max_rx_freq_mhz;
sites.rx_freq_all_mhz(above) = NaN;
sites.rx_freq_mhz(sites.rx_freq_mhz > opts.max_rx_freq_mhz) = NaN;
sites.freq_mhz = sites.rx_freq_mhz;

if opts.freq_rule == "lowest_fdr"   % a blank Original Freq1: use the first later frequency
    [has, c] = max(isfinite(sites.rx_freq_all_mhz), [], 2);
    k = find(has);
    sites.rx_freq_mhz(k) = sites.rx_freq_all_mhz(sub2ind(size(sites.rx_freq_all_mhz), k, c(k)));
    sites.freq_mhz = sites.rx_freq_mhz;
end
later = sites.rx_freq_mhz > 0 & isnan(sites.rx_freq_all_mhz(:, 1));   % red team CR-02
if any(later)
    warning("p2p:LaterFrequencyUsed", "%d receive sites use a later frequency, because the other end's Original Freq1 is blank or above the limit.", nnz(later));
end
no_ant = ~isfinite(sites.rx_ant_gain_mb) | ~isfinite(sites.ant_diamter_m) | ~isfinite(sites.rx_height);
no_freq = ~isfinite(sites.rx_freq_mhz) | sites.rx_freq_mhz <= 0;
reason = strings(height(sites), 1);
reason(no_freq) = "no receive frequency";
too_high = no_freq & any(above, 2);
if opts.freq_rule == "first"
    too_high = no_freq & above(:, 1);
end
reason(too_high) = sprintf("receive frequency above %g MHz", opts.max_rx_freq_mhz);
reason(no_ant) = "no antenna data";
drop = no_ant | no_freq;
skipped = sites(drop, ["data_label1", "study_link_id", "link_site", "workbook_row"]);
skipped.reason = reason(drop);
sites = sites(~drop, :);
if any(drop)
    warning("p2p:SitesSkipped", ...
        "%d of %d receive sites left out: %d with no antenna data, %d with no receive frequency, %d that receive only above %g MHz (see skipped).", ...
        nnz(drop), numel(drop), nnz(no_ant), nnz(no_freq & ~too_high & ~no_ant), nnz(too_high & ~no_ant), opts.max_rx_freq_mhz);
end
end

function v = optional_text(links, name)
% A text column the workbook may not have (RP-02): blank strings when absent
if ismember(name, string(links.Properties.VariableNames))
    v = strtrim(string(links.(name)));
    v(ismissing(v)) = "";
else
    v = repmat("", height(links), 1);
end
end
