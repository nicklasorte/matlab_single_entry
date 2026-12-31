function files = p6_figures_rev1(folder, q, pea, edges)
%P6_FIGURES_REV1 Part 6 figures: PEAs by channel, and the free MHz map.
%   files = P6_FIGURES_REV1(folder, q, pea, edges)
%     q      one element of part6_channel_zones_rev1's output
%     pea    census_2020_dataset PEA cell (column 2 number, 3 [lat lon] boundary)
%     edges  channels by 2 (MHz)
%   V18_pea_by_channel.png  the 50 most populated PEAs against the channels
%   V19_free_mhz_map.png    free MHz in each PEA
%   They show areas only, with no site locations.
%
%   Built-ins: imagesc, geoplot with geopolyshape, geobasemap, exportgraphics.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    folder (1, 1) string {mustBeFolder}
    q (1, 1) struct
    pea cell
    edges {mustBeNumeric, mustBeFinite, mustHaveTwoColumns(edges)}      % MHz
end

T = q.pea_free_spectrum;                                      % already most populated first
C = size(edges, 1);
files = strings(1, 2);
note = "Only these P2P receivers, one base station at a time. " + limit_text(q.name);
if q.zone_type == "radial_unfilled"
    note = note + " Zones without the fill near the receiver.";
end
left = q.summary.in_band_receivers_without_zone;
if left > 0
    note = note + " Upper limit: " + left + " receivers that hear the band have no zone yet.";
end

% V18: 0 blocked by a channel that overlaps, 1 blocked with no overlap, 2 free
m = min(50, height(T));
[~, at] = ismember(T.pea_number(1:m), q.pea_channels.pea_number(1:C:end));
grid = @(v) reshape(v, C, []).';
free = grid(q.pea_channels.free);
free_o = grid(q.pea_channels.free_overlap_only);
v = double(free_o(at, :)) + double(free(at, :));
f = figure(Visible="off", Color="w", Position=[100 100 900 1100]);
theme(f, "light");                                             % text is unreadable on white in dark mode
closer = onCleanup(@() close(f(isvalid(f))));
ax = axes(f, Position=[0.34 0.08 0.62 0.83]);
imagesc(ax, v, [0 2]);
colormap(ax, [0.35 0.35 0.35; 0.75 0.75 0.75; 0.10 0.45 0.75]);
bar = colorbar(ax, "northoutside");
bar.Ticks = [1/3 1 5/3];
bar.TickLabels = ["Blocked, overlaps a receiver", "Blocked, no overlap", "Free"];
ax.YTick = 1:m;
ax.YTickLabel = T.pea_name(1:m);
ax.XTick = 1:C;
ax.XTickLabel = compose("%g", edges(:, 1));
ax.TickLength = [0 0];
ax.FontSize = 8;
if isfield(q, "channel_mhz") && ~isnan(q.channel_mhz)
    xlabel(ax, sprintf("Low edge of the %g MHz channel (MHz)", q.channel_mhz));
else
    xlabel(ax, "Low edge of the channel (MHz)");
end
annotation(f, "textbox", [0.02 0.955 0.96 0.04], String=sprintf("%d of the %d most populated PEAs have a free channel", nnz(any(v == 2, 2)), m), ...
    EdgeColor="none", FontSize=15, FontWeight="bold");
files(1) = p5_fig_save_rev1(f, folder, "V18_pea_by_channel", note);

% V19
[~, at] = ismember(T.pea_number, cell2mat(pea(:, 2)));
b = pea(at, 3);
shape = geopolyshape(cellfun(@(p) p(:, 1).', b, UniformOutput=false), cellfun(@(p) p(:, 2).', b, UniformOutput=false));
G = table(shape, T.free_mhz, VariableNames=["Shape", "free_mhz"]);
f = figure(Visible="off", Color="w", Position=[100 100 1200 780]);
theme(f, "light");
closer2 = onCleanup(@() close(f(isvalid(f))));
gx = geoaxes(f);
geoplot(gx, G, ColorVariable="free_mhz", FaceAlpha=0.75, EdgeColor=[1 1 1]);
colormap(gx, [0.35 0.35 0.35; linspace(0.80, 0.05, 63).', linspace(0.88, 0.30, 63).', linspace(0.95, 0.60, 63).']);
clim(gx, [0, max(edges(:, 2)) - min(edges(:, 1))]);
bar = colorbar(gx);
bar.Label.String = "MHz free of P2P zones (dark gray: none)";
geolimits(gx, [24 50], [-125 -66]);
try
    geobasemap(gx, "grayland")                                % an offline basemap
catch
    geobasemap(gx, "none")
end
title(gx, sprintf("%d of %d PEAs have at least one free channel", nnz(T.free_channels > 0), height(T)), FontSize=15);
subtitle(gx, "Lower 48 states shown");
files(2) = p5_fig_save_rev1(f, folder, "V19_free_mhz_map", note);
clear closer closer2
end

function s = limit_text(name)
% Plain-language name of the limit case, for the note under a figure
s = "Limit case: " + name + ".";
if name == "limits"
    s = "Limit outside a channel: absolute (dBm/MHz).";
elseif startsWith(name, "down_")
    s = "Outside a channel: " + extractBetween(name, "down_", "dB") + " dB down in the band.";
end
end

function mustHaveTwoColumns(edges)
if size(edges, 2) ~= 2
    error("p2p:Part6Inputs", "edges needs two columns, the low and high edge of each channel. Got %d.", size(edges, 2));
end
end
