function files = p5_more_figures_rev1(out, folder)
%P5_MORE_FIGURES_REV1 Part 5's figures V8 to V17.
%   files = P5_MORE_FIGURES_REV1(out, folder) writes one PNG per figure and
%   returns their paths. out can be load(part5_results.mat). Numbers and
%   headlines come from p5_figure_numbers_rev1; this function only draws.
%     V8   outline of the typical zone        V13  four shape families
%     V9   contour lines on the stack         V14  area by angle and distance
%     V10  share of zones past each distance  V15  area against receiver values
%     V11  every receiver as one row          V16  needle map (real locations)
%     V12  front minus back, in order         V17  the link check, in order
%   V13 needs 20 receivers with points in every window. V17 needs the link check.
%
%   Built-ins: polyshape (considered for V8; patch is enough), contour, clabel,
%   stairs, imagesc, bar, heatmap (considered for V14; it can't share the
%   page style), geoplot, reckon, exportgraphics.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    out (1, 1) struct
    folder (1, 1) string {mustBeFolder}
end
N = p5_figure_numbers_rev1(out);
R = out.receivers;
s = out.summary;
who = sprintf("%d receivers", s.receivers);
if s.receivers < s.receivers_in_run
    who = sprintf("%d of %d receivers (run not finished)", s.receivers, s.receivers_in_run);
end
c.accent = [0.80 0.33 0.00];
c.gray = [0.55 0.55 0.55];
c.dark = [0.25 0.25 0.25];
thin = "Behind the antenna, points start about 15 km out, so a shorter zone reads as 0.";
files = strings(0, 1);

% V8: outline of the typical zone, main beam up
f = page([900 860]);
ax = plan_axes(f, 1.1*max([N.typical(3, :), 10]), c);
a = (0:10:360);
wrap = @(v) v([1:36, 1]);
ok = all(isfinite(N.typical), 1);
if all(ok)
    lo = wrap(N.typical(1, :));
    hi = wrap(N.typical(3, :));
    patch(ax, [hi.*sind(a), fliplr(lo.*sind(a))], [hi.*cosd(a), fliplr(lo.*cosd(a))], c.gray, FaceAlpha=0.3, EdgeColor="none");
end
m = wrap(N.typical(2, :));
plot(ax, m.*sind(a), m.*cosd(a), "-", Color=c.accent, LineWidth=2.5);
plot(ax, 0, 0, "k^", MarkerFaceColor="k");
text(ax, 0, m(1), "  Median", Color=c.accent, FontWeight="bold", VerticalAlignment="bottom");
text(ax, N.typical(3, 13)*sind(120), N.typical(3, 13)*cosd(120), "  Middle half of receivers", Color=c.dark);
heading(ax, N.title.V8, "Farthest exceeding point in each 10-degree window, each antenna turned up. " + who);
files(end + 1) = p5_fig_save_rev1(f, folder, "V8_typical_zone", "Each direction's median is taken by itself, so no one receiver has this outline.");

% V9: contour lines
f = page([900 860]);
ax = plan_axes(f, 160, c);
g = sqrt(numel(out.stack.x));
v = out.stack.x(1:g:end);
z = 100*reshape(out.stack.share, g, g);
z(isnan(z)) = 0;
line_colors = [0.75 0.75 0.75; 0.45 0.45 0.45; c.accent];
levels = [10 25 50];
for k = 1:3
    [cm, h] = contour(ax, v, v, z, levels(k)*[1 1], LineColor=line_colors(k, :), LineWidth=1 + k/2);
    if ~isempty(cm)
        clabel(cm, h, FontSize=9, Color=c.dark, LabelSpacing=600);
    end
end
plot(ax, 0, 0, "k^", MarkerFaceColor="k");
heading(ax, N.title.V9, "Lines where 10%, 25%, and 50% of receivers exceed, each antenna turned up. " + who);
files(end + 1) = p5_fig_save_rev1(f, folder, "V9_contours", "Not smoothed: smoothing would hide the main beam, which is one or two 4 km cells wide. A share of receivers, not a chance of interference at a real place.");

% V10: share of zones that reach at least each distance
f = page([1000 640]);
ax = axes(f);
hold(ax, "on")
sets = {N.any_km, R.front_km, R.back_km};
names = ["Any direction", "In front", "Behind"];
shades = [c.dark; c.gray; c.accent];
for k = 1:3
    x = sort(sets{k}(isfinite(sets{k})));
    if isempty(x)                                             % no receiver has points in this direction
        continue
    end
    y = 100*(numel(x):-1:1).'/numel(x);
    stairs(ax, [0; x], [y(1); y], "-", Color=shades(k, :), LineWidth=2);
    at = find(y <= 85 - 25*(k - 1), 1);                       % labels at different heights
    if ~isempty(at)
        text(ax, x(at), y(at), "  " + names(k), Color=shades(k, :), FontWeight="bold");
    end
end
xline(ax, 100, ":", Color=c.dark);
xlim(ax, [0 Inf])
ylim(ax, [0 100])
grid(ax, "on")
xlabel(ax, "Distance (km)")
ylabel(ax, "Receivers whose zone reaches at least this far (%)")
heading(ax, N.title.V10, "In front and behind: within 3 degrees. " + who);
files(end + 1) = p5_fig_save_rev1(f, folder, "V10_distance_curves", thin);

% V11: every receiver as a row
f = page([900 1000]);
ax = axes(f);
imagesc(ax, -180:10:170, 1:size(N.rows, 1), N.rows, AlphaData=double(isfinite(N.rows)));
ax.Color = [0.85 0.88 0.92];                                  % no points
colormap(ax, ramp());
clim(ax, [0 max(prctile(N.rows(:), 99), 1)])
cb = colorbar(ax);
cb.Label.String = "Farthest exceeding point (km)";
xticks(ax, -180:45:180)
xlabel(ax, "Angle from the main beam (degrees, right is positive)")
ylabel(ax, "Receivers, longest zone first")
heading(ax, N.title.V11, "One row for each receiver. " + who);
files(end + 1) = p5_fig_save_rev1(f, folder, "V11_every_receiver", "Blue-gray: no simulated points. " + thin);

% V12: front minus back, in order
f = page([1000 640]);
ax = axes(f);
hold(ax, "on")
x = (1:numel(N.gap_km)).';
neg = N.gap_km < 0;
if any(~neg)
    bar(ax, x(~neg), N.gap_km(~neg), 1, FaceColor=c.gray, EdgeColor="none");
end
if any(neg)
    bar(ax, x(neg), N.gap_km(neg), 1, FaceColor=c.accent, EdgeColor="none");
    text(ax, find(neg, 1), 0, "Longer behind  ", Color=c.accent, FontWeight="bold", HorizontalAlignment="right", VerticalAlignment="top");
end
xlim(ax, [0 max(numel(x), 1) + 1])
grid(ax, "on")
xlabel(ax, "Receivers, in order")
ylabel(ax, "Front distance minus back distance (km)")
heading(ax, N.title.V12, "Both within 3 degrees. " + who);
files(end + 1) = p5_fig_save_rev1(f, folder, "V12_front_minus_back", thin);

% V13: shape families
if ~isempty(N.family)
    f = page([1000 1000]);
    tl = tiledlayout(f, 2, 2, TileSpacing="compact", Padding="loose");
    lim = 1.1*max(N.family_km, [], "all");
    a = 0:10:360;
    for k = 1:4
        ax = plan_axes(tl, lim, c);
        r = N.family_km(k, [1:19, 18:-1:1]);
        patch(ax, r.*sind(a), r.*cosd(a), c.accent, FaceAlpha=0.25, EdgeColor=c.accent, LineWidth=2);
        plot(ax, 0, 0, "k^", MarkerFaceColor="k");
        in = N.family == k;
        title(ax, sprintf("Family %d: %d receivers", k, nnz(in)));
        subtitle(ax, sprintf("Front %.0f km, behind %.0f km, median ground height %.0f m", r(1), r(19), ...
            median(R.Ground_Elevation_m(in), "omitnan")), FontSize=9);
    end
    title(tl, N.title.V13, FontWeight="bold");
    subtitle(tl, "Median outline of each family, main beam up, one scale. " + who);
    files(end + 1) = p5_fig_save_rev1(f, folder, "V13_shape_families", "Grouped by k-means on distance by angle, both sides averaged. Four is a choice; a family is a description, not a class.");
end

% V14: area by angle and distance
f = page([1000 620]);
ax = axes(f);
imagesc(ax, 100*N.area_share);
colormap(ax, ramp());
top = max(100*N.area_share, [], "all");
clim(ax, [0 max(top, 1)])
for i = 1:5
    for j = 1:5
        v = 100*N.area_share(i, j);
        ink = c.dark;
        if v > 0.4*top
            ink = [1 1 1];
        end
        text(ax, j, i, sprintf("%.1f%%", v), HorizontalAlignment="center", Color=ink, FontSize=12);
    end
end
e = N.angle_edges;
yticks(ax, 1:5)
yticklabels(ax, compose("%d to %d degrees (%.0f%%)", e(1:5).', e(2:6).', 100*sum(N.area_share, 2)))
xticks(ax, 1:5)
e = N.km_edges;
xticklabels(ax, [compose("%d to %d km", e(1:4).', e(2:5).'); "Over 150 km"] + compose(" (%.0f%%)", 100*sum(N.area_share, 1).'))
xlabel(ax, "Distance from the receiver")
ylabel(ax, "Angle off the main beam")
heading(ax, N.title.V14, "Share of the average receiver's exceeding area. " + who);
files(end + 1) = p5_fig_save_rev1(f, folder, "V14_area_by_angle", "The bands differ in size: 0 to 10 degrees is 6% of all directions. From 4 km cells, so the nearest band is coarse.");

% V15: area against four receiver values
f = page([1000 900]);
tl = tiledlayout(f, 2, 2, TileSpacing="compact", Padding="loose");
labels = ["Ground height (m)", "Antenna height (m)", "Dish diameter (m)", "FDR (dB)"];
[~, best] = max(abs(N.rho));
for k = 1:4
    ax = nexttile(tl);
    hold(ax, "on")
    x = R.(N.drivers(k));
    ink = c.gray;
    if k == best
        ink = c.accent;
    end
    scatter(ax, x, R.area_km2/1000, 16, ink, "filled", MarkerFaceAlpha=0.5);
    grid(ax, "on")
    ylim(ax, [0 Inf])
    xlabel(ax, labels(k))
    ylabel(ax, "Area (1,000 km^2)")
    title(ax, sprintf("Rank correlation %.2f", N.rho(k)), FontWeight="normal", FontSize=11);
end
title(tl, N.title.V15, FontWeight="bold");
subtitle(tl, "Exceeding area of each receiver. " + who);
files(end + 1) = p5_fig_save_rev1(f, folder, "V15_area_drivers", "A correlation isn't a cause: these values go together, and nearby terrain isn't shown.");

% V16: needle map
f = page([1200 780]);
gx = geoaxes(f);
hold(gx, "on")
ell = wgs84Ellipsoid("km");
draw = [R.front_km, R.back_km];
draw(isnan(draw)) = 0;
for k = [2 1]
    [la, lo] = reckon(R.latitude, R.longitude, draw(:, k), R.gs_azimuth + 180*(k == 2), ell);
    yy = [R.latitude, la, NaN(height(R), 1)].';
    xx = [R.longitude, lo, NaN(height(R), 1)].';
    ink = [c.dark; c.accent];
    label = ["In front of the antenna", "Behind the antenna"];
    geoplot(gx, yy(:), xx(:), "-", Color=ink(k, :), LineWidth=1.2, DisplayName=label(k));
end
gx.Scalebar.Visible = "off";
legend(gx, Location="southwest");
try
    geobasemap(gx, "streets-light")
catch
    geobasemap(gx, "grayland")                                % no internet: an offline basemap
end
heading(gx, N.title.V16, who + ". Real locations: keep private.");
files(end + 1) = p5_fig_save_rev1(f, folder, "V16_needle_map", thin);

% V17: the link check, in order
if ~isempty(N.link_db)
    f = page([1000 640]);
    ax = axes(f);
    hold(ax, "on")
    x = (1:numel(N.link_db)).';
    over = N.link_db > 20;
    scatter(ax, x(~over), N.link_db(~over), 14, c.gray, "filled", DisplayName="Clear, or nearly");
    scatter(ax, x(over & ~N.stays), N.link_db(over & ~N.stays), 34, c.dark, "o", LineWidth=1.2, DisplayName="Blocked, clears with a small shift");
    scatter(ax, x(N.stays), N.link_db(N.stays), 40, c.accent, "^", "filled", DisplayName="Blocked, stays blocked");
    yline(ax, 20, ":", Color=c.dark, HandleVisibility="off");
    text(ax, 1, 20, "20 dB limit", Color=c.dark, VerticalAlignment="bottom");
    legend(ax, Location="northwest");
    xlim(ax, [0 numel(x) + 1])
    grid(ax, "on")
    xlabel(ax, "Receivers, in order")
    ylabel(ax, "Loss over free space on the receiver's own link (dB)")
    heading(ax, N.title.V17, "Each link is in use, so its path should be nearly clear. " + who);
    files(end + 1) = p5_fig_save_rev1(f, folder, "V17_link_check", "Small shift: either end moves 30 or 100 m, or both antennas go up 10 m. Both ends of a link show the same loss.");
end
files = files(:);
end

function f = page(sz)
% A hidden white figure of the given size (pixels)
f = figure(Visible="off", Color="w", Position=[50 50 sz], Theme="light");
end

function heading(ax, headline, sub)
% Set the title and the subtitle
title(ax, headline);
subtitle(ax, sub);
end

function ax = plan_axes(parent, half_km, c)
% A square plan view, main beam up, with distance rings
if isa(parent, "matlab.graphics.layout.TiledChartLayout")
    ax = nexttile(parent);
else
    ax = axes(parent);
end
hold(ax, "on")
axis(ax, "equal")
xlim(ax, half_km*[-1 1])
ylim(ax, half_km*[-1 1])
steps = [5 10 20 25 50 100];
step = steps(find(half_km ./ steps <= 5, 1));
if isempty(step)
    step = 100;
end
t = 0:360;
for r = step:step:half_km
    plot(ax, r*sind(t), r*cosd(t), "-", Color=[0.85 0.85 0.85]);
    text(ax, r*sind(45), r*cosd(45), r + " km", Color=c.dark, FontSize=8);
end
xlabel(ax, "Right of the antenna (km)")
ylabel(ax, "In front of the antenna (km)")
end

function m = ramp()
% Color map from white to dark red, 256 steps
m = interp1([0 0.02 0.3 1], [1 1 1; 0.99 0.90 0.78; 0.90 0.45 0.10; 0.35 0.08 0.02], linspace(0, 1, 256));
end
