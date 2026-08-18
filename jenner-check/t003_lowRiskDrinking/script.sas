/* jenner-check bundle: WatDurCodeGroup/ribosome
 * Source: src/validate.sas + src/lowRiskDrinking.sas (unmodified macro
 * definitions, copied verbatim from the repo).
 *
 * lowRiskDrinking is ribosome's most involved derivation: it recreates
 * ALWDVLTR (the 2016 CCHS errata fix cited in the macro's own comment)
 * from a run of ALW_010-ALW_040 weekly-drink variables and ALWDVWKY,
 * branching on DHH_SEX-specific thresholds, then applies the
 * adultsOnly=TRUE population exclusion. The driving DATA step below is
 * new (mock cchs_data covering the DOALW-skip, missing-code, low-risk,
 * high-risk, and under-19-exclusion branches); the macro bodies above
 * it are the repo's, byte-for-byte.
 */

%macro validate(data=,include=);
%local data include;
%if %length(&data)=0 %then %do;
   %let _varflag=E;
   %let _varmsg= A dataset name is required for parameter OUT!;
   %goto err_exit;
%end;
%else %do;
   %let _dsid=%sysfunc(exist(&data,data));
   %if &_dsid=0 %then %do;
      %let _varflag=E;
      %let _varmsg= The dataset &data does not exist!;
      %goto err_exit;
   %end;
%end;
%if %length(&include) ne 0 %then %do;
  %let _dsid=%sysfunc(open(&data));
  %local count this_var;
  %let count=1;
  %let this_var = %qscan(&include,&count,%str( ));
  %do %while(&this_var ne);
    %let _varnum=%sysfunc(varnum(&_dsid,&this_var));
    %if &_varnum=0 %then %do;
       %let _varflag=E;
       %let _varmsg= The variable &this_var does not exits in the dataset &data.!;
       %goto err_exit;
    %end;
    %let count = %eval(&count+1);
    %let this_var = %qscan(&demographics,&count,%str( ));
  %end;
%end;
%goto clean_exit;

%err_exit:
   %put ====================================================;
   %put The following error occurred while running the macro:;
   %put &_varmsg;
   %put;
   %put Please review input and try again.;
   %put;
   %put The macro will stop execution.;
   %put ====================================================;
   %abort;
%clean_exit:
   %put ====================================================;
   %put No invalid parameters were detected.;
   %put The macro will continue dummy coding.;
   %put ====================================================;

%mend validate;

/* ===========================================
 * Dummy code for Canadian Low-Risk Drinking Guidelines
 *
 * Default output var = lowRiskDrinking
 * ===========================================
 * | Code | Description                      |
 * | --------------------------------------- |
 * | 1    | Drinks according to LRDG         |
 * | 0    | Does not drink according to LRDG |
 * | .    | Required info is missing         |
 * |=========================================|
 *
 * Population exclusions
 * =====================
 * 1. Respondents less than 19
 *
 * Low-risk drinking is defined according to the
 * Canadian Centre on Substance Use and Addiction
 * http://www.ccdus.ca/Eng/topics/alcohol/drinking-guidelines/Pages/default.aspx
 * ----------------------------------------------
 * 11+ per week or 3+ per day -- Females
 * 16+ per week or 4+ per day  -- Males
 * ==============================================
 */
%macro lowRiskDrinking(out=lowRiskDrinking,
                       cchs_data=,
                       demographics=,
                       adultsOnly=true);
%local out cchs_data demographics adultsOnly;
  /*Parameter validation*/
  %validate(data=&cchs_data,include=&demographics)
  data &out;
    set &cchs_data.(keep=ont_id doalw alc_005 alc_010 alw: dhh_age dhh_sex &demographics);
  /* Fix an error in the original data -- see 2016 CCHS Errata */
    if DOALW = 2 then ALWDVLTR = 6;
    else if ALC_005 = 2 then ALWDVLTR = 6;
    else if ALC_005 IN (7, 8, 9) or
            ALC_010 IN (7, 8, 9) or
            ALW_005 IN (7, 8, 9) or
            ALW_010 IN (997, 998, 999) or
            ALW_015 IN (997, 998, 999) or
            ALW_020 IN (997, 998, 999) or
            ALW_025 IN (997, 998, 999) or
            ALW_030 IN (997, 998, 999) or
            ALW_035 IN (997, 998, 999) or
            ALW_040 IN (997, 998, 999) then ALWDVLTR = 9;
    else if (DHH_SEX = 1 and
              (ALW_010 in (4:995) or
               ALW_015 in (4:995) or
               ALW_020 in (4:995) or
               ALW_025 in (4:995) or
               ALW_030 in (4:995) or
               ALW_035 in (4:995) or
               ALW_040 in (4:995) or
               ALWDVWKY in (16:995))) OR
            (DHH_SEX = 2 and
               (ALW_010 in (3:995) or
                ALW_015 in (3:995) or
                ALW_020 in (3:995) or
                ALW_025 in (3:995) or
                ALW_030 in (3:995) or
                ALW_035 in (3:995) or
                ALW_040 in (3:995) or
                ALWDVWKY in (11:995))) then ALWDVLTR = 1;
    else if (ALW_005 = 2 or ALC_010 = 2 or
              (DHH_SEX = 1 and
                ALW_010 =< 3 and
                ALW_015 =< 3 and
                ALW_020 =< 3 and
                ALW_025 =< 3 and
                ALW_030 =< 3 and
                ALW_035 =< 3 and
                ALW_040 =< 3 and
                ALWDVWKY <= 15)) OR
              (DHH_SEX = 2 and
                ALW_010 =< 2 and
                ALW_015 =< 2 and
                ALW_020 =< 2 and
                ALW_025 =< 2 and
                ALW_030 =< 2 and
                ALW_035 =< 2 and
                ALW_040 =< 2 and
                ALWDVWKY <= 10) then ALWDVLTR = 2;
    select(alwdvltr);
      when(1) lowRiskDrinking = 0;
      when(2,6) lowRiskDrinking = 1;
      when(9) lowRiskDrinking = .;
    end;
    /*Population exclusions*/
%if %upcase(&adultsOnly) = TRUE %then %do;
    if dhh_age < 19 then do;
      lowRiskDrinking = .;
      exclude = 1;
    end;
%end;
%else %if %upcase(&adultsOnly) = FALSE %then %do;
  %put ======================================;
  %put Population exclusion was not applied;
  %put ======================================;
%end;
%else %do;
  %put ======================================;
  %put The following error occurred:;
  %put Valid options for adultsOnly are TRUE or FALSE.;
  %put Please review and try again.;
  %put The macro will stop execution.;
  %put ======================================;
  %abort;
%end;
run;
%mend lowRiskDrinking;

/* --- mock cchs_data (synthetic, shaped like the codebook the macro
   documents: doalw 1=drank in last 12mo/2=did not; alc_005/alc_010
   screening; alw_005/010..040 daily drink counts; alwdvwky weekly
   total; dhh_sex 1=male/2=female) --- */
data work.mock_cchs;
  length ont_id 8 doalw alc_005 alc_010 alw_005 alw_010 alw_015 alw_020
         alw_025 alw_030 alw_035 alw_040 alwdvwky dhh_age dhh_sex 8;
  input ont_id doalw alc_005 alc_010 alw_005 alw_010 alw_015 alw_020
        alw_025 alw_030 alw_035 alw_040 alwdvwky dhh_age dhh_sex;
  datalines;
3001 2 1 1 1 0 0 0 0 0 0 0 0  34 1
3002 1 2 1 1 0 0 0 0 0 0 0 0  29 2
3003 1 1 1 1 5 0 0 0 0 0 0 20  22 1
3004 1 1 1 1 2 1 0 0 0 0 0 12  31 2
3005 1 1 1 2 0 0 0 0 0 0 0  0  40 1
3006 1 1 1 1 1 1 1 0 0 0 0  8  25 2
3007 1 1 1 1 3 3 3 3 3 3 3 21  45 1
3008 1 1 1 1 998 0 0 0 0 0 0  0  33 1
3009 1 1 1 1 0 0 0 0 0 0 0  0  17 2
3010 1 1 1 1 1 1 1 1 1 1 1  9  28 2
;
run;

%lowRiskDrinking(out=work.lrd_out, cchs_data=work.mock_cchs, adultsOnly=TRUE)

proc print data=work.lrd_out noobs;
  var ont_id dhh_age dhh_sex lowRiskDrinking exclude;
  title "lowRiskDrinking output, adultsOnly=TRUE (mock CCHS sample)";
run;

proc freq data=work.lrd_out;
  tables lowRiskDrinking*exclude / missing;
  title "lowRiskDrinking x exclude cross-tab";
run;
