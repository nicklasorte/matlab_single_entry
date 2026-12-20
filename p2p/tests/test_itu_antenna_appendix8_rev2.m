classdef test_itu_antenna_appendix8_rev2 < matlab.unittest.TestCase
    %TEST_ITU_ANTENNA_APPENDIX8_REV2 Appendix 8 gain without Phased Array System Toolbox.
    %   itu_antenna_appendix8_annex3_rev2 needs no toolbox beyond MATLAB:
    %   the wavelength is c/f with c = 299,792,458 m/s (the value
    %   freq2wavelen uses), and the gains equal the lib original's, which
    %   calls freq2wavelen. Run with: runtests('test_itu_antenna_appendix8_rev2')

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            src = fullfile(root, "src", "p2p");
            if ~isfolder(src)
                src = fullfile(root, "src");             % the public copy (matlab_single_entry/p2p)
            end
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(src));
        end
    end

    methods (Test)
        function no_phased_array_toolbox(tc)
            [~, p] = matlab.codetools.requiredFilesAndProducts(which("itu_antenna_appendix8_annex3_rev2"), "toponly");
            tc.verifyEqual(string({p.Name}), "MATLAB", "the function needs a toolbox beyond MATLAB");
        end

        function wavelength_is_c_over_f(tc)
            % D/lambda = 1.8 m / (299792458 / 7.125e9) = 42.7795...; option B
            % (G < 48 dBi, D/lambda < 100). At 0 degrees the gain is G.
            g = itu_antenna_appendix8_annex3_rev2(1, 7125, 1.8, 40.8, 0);
            tc.verifyEqual(g(1, 2), 40.8, AbsTol=1e-12);
            % Far sidelobe: -10 dBi for option B past 48 degrees (Appendix 8,
            % Annex 3: G = 10 - 10 log10(D/lambda) from 48 to 180 degrees)
            g = itu_antenna_appendix8_annex3_rev2(1, 7125, 1.8, 40.8, 120);
            d_lambda = 1.8/(299792458/7.125e9);
            tc.verifyEqual(g(1, 2), 10 - 10*log10(d_lambda), AbsTol=1e-12);
        end

        function matches_lib_original(tc)
            tc.assumeTrue(license("test", "Phased_Array_System_Toolbox") && ~isempty(which("freq2wavelen")), ...
                "the lib original calls freq2wavelen (Phased Array System Toolbox)");
            root = fileparts(fileparts(mfilename("fullpath")));
            lib = [fullfile(root, "external", "matlab_single_entry", "lib"), fullfile(fileparts(root), "lib")];
            lib = lib(isfolder(lib));
            tc.assumeNotEmpty(lib, "matlab_single_entry lib not found");
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(lib(1)));
            phi = (0:0.5:180).';
            for c = [7125 1.8 40.8; 7125 3.0 48.5; 6000 0.6 33.0].'      % options B, A, B
                got = itu_antenna_appendix8_annex3_rev2(1, c(1), c(2), c(3), phi);
                [~, ref] = evalc("itu_antenna_appendix8_annex3(1, c(1), c(2), c(3), phi)");
                tc.verifyEqual(got(:, 2), ref(:, 2), "AbsTol", 1e-12, mat2str(c));
            end
        end
    end
end
