/* jenner-check bundle: WatDurCodeGroup/ribosome
 * Source: src/validate.sas + src/secondHandSmoke.sas (unmodified
 * macro definitions, copied verbatim from the repo).
 *
 * secondHandSmoke exercises two syntax forms none of the other
 * ribosome bundles cover: the positional variable-range keep
 * (mac_005--mac_015, ets_030--ets_040) and an inline "fix an error
 * in the coding" repair step ahead of the dummy-code SELECTs, plus
 * the nonSmokersOnly=TRUE exclusion branch. The driving DATA step at
 * the bottom is new (mock cchs_data ordering mac_005/mac_010/mac_015
 * and ets_030/ets_035/ets_040 adjacently, as the -- range syntax
 * requires); the macro bodies above are the repo's, byte-for-byte.
 */

%macro validate(data=,include=);
%local data include;
/*********************************************************/
/*   Parameter validation                         */
/*********************************************************/
/*parameter validation -- input dataset */
%if %length(&data)=0 %then %do;
   %let _varflag=E;
   %let _varmsg= A dataset name is required for parameter OUT!;
   %goto err_exit;
%end;
%else %do;
   %let _dsid=%sysfunc(exist(&data,data)); /* check that &data exists */
   %if &_dsid=0 %then %do;
      %let _varflag=E;
      %let _varmsg= The dataset &data does not exist!;
      %goto err_exit;
   %end;
%end;

/* parameter validation -- demographic variables */
/*Loop through each demographic variable*/
%if %length(&include) ne 0 %then %do;
  %let _dsid=%sysfunc(open(&data)); /* DATA parameter from macro definition */
  %local count this_var;
  %let count=1;
  %let this_var = %qscan(&include,&count,%str( ));
  %do %while(&this_var ne);
    %let _varnum=%sysfunc(varnum(&_dsid,&this_var)); 
    %if &_varnum=0 %then %do; /* variable not found -- throw warning */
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
   /* Print the errors to the log */
   %put ====================================================;
   %put The following error occurred while running the macro:;
   %put &_varmsg;
   %put;
   %put Please review input and try again.;
   %put;
   %put The macro will stop execution.;
   %put ====================================================;
   /* When an error is encountered, stop execution of program */
   %abort;
%clean_exit:
   %put ====================================================;
   %put No invalid parameters were detected.;
   %put The macro will continue dummy coding.;
   %put ====================================================;

%mend validate;
/* ===========================================
 * Dummy code for second-hand smoke exposure
 *
 * Default output var = [ etsWork, etsVehicle, etsPublic, etsAny ]
 * ===========================================
 * | Code | Description                      |
 * | --------------------------------------- |
 * | 1    | Exposed to second-hand smoke     |
 * |      | almost everyday                  |
 * | 0    | Not exposed                      |
 * | .    | Required info is missing         |
 * |=========================================| 
 *
 * Population exclusions
 * =====================
 * 1. Respondents who identfy as smokers
 * 
 * ----------------------------------------------
 * This indicator is a combination of exposure at 
 * work/home; in public; in a private vehicle
 * ==============================================
 */
%macro secondHandSmoke(out=secondHandSmoke,
                     cchs_data=,
                     demographics=,
                     nonSmokersOnly=TRUE);
%local out cchs_data demographics nonSmokersOnly;
  /*Parameter validation*/
  %validate(data=&cchs_data,include=&demographics)
  data &out;
    set &cchs_data.(keep=ont_id adm_prx smk_005 mac_005--mac_015 ets_005 ets_030--ets_040 &demographics);
    /*fix an error in the coding*/
    if mac_005 not in(1,2) and mac_010 ne 1 then ets_030 = 6;
    if mac_005 ne 4 and mac_015 ne 1 then ets_030 = 6;
    if adm_prx = 1 and smk_005 = 1 then do;
      ets_030 = 6;
      ets_035 = 6;
      ets_040 = 6;
    end;
    /* exposure dummy codes */
    select(ets_030);
      when(1) etsWorkSchool = 1;
      when(2,6) etsWorkSchool = 0;
      otherwise etsWorkSchool = .;
    end;
    select(ets_035);
      when(1) etsPublic = 1;
      when(2,6) etsPublic = 0;
      otherwise etsPublic = .;
    end;
    select(ets_040);
      when(1) etsVehicle = 1;
      when(2,6) etsVehicle = 0;
      otherwise etsVehicle = .;
    end;
    if etsWorkSchool = 1 or etsVehicle = 1 or etsPublic = 1 then etsAny = 1;
    else if etsWorkSchool = . and etsVehicle = . and etsPublic = . then etsAny = .;
    else etsAny = 0;
    /*Population exclusions*/
%if %upcase(&nonSmokersOnly) = TRUE %then %do;
    if smk_005 = 1 then do;
      etsWorkSchool = .;
      etsVehicle = .;
      etsPublic = .;
      etsAny = .;
      exclude = 1;
    end;
%end;
%else %if %upcase(&nonSmokersOnly) = FALSE %then %do;
  %put ======================================;
  %put Population exclusion was not applied;
  %put ======================================;
%end;
%else %do;
  %put ======================================;
  %put The following error occurred:;
  %put Valid options for nonSmokersOnly are TRUE or FALSE.;
  %put Please review and try again.;
  %put The macro will stop execution.;
  %put ======================================;
  %abort;
%end;
run;
%mend secondHandSmoke;

/* --- mock cchs_data (synthetic, shaped like the codebook the macro
   documents: adm_prx 1=proxy/2=self; smk_005 1=daily smoker/2/3=not;
   mac_005/010/015 and ets_030/035/040 in adjacent declared order, as
   required by the -- range syntax the macro uses; 1=yes/2=no/6=NA) --- */
data work.mock_cchs;
  length ont_id adm_prx smk_005 mac_005 mac_010 mac_015
         ets_005 ets_030 ets_035 ets_040 8;
  input ont_id adm_prx smk_005 mac_005 mac_010 mac_015
        ets_005 ets_030 ets_035 ets_040;
  datalines;
5001 2 3 1 6 6 1 1 2 1
5002 2 2 4 6 1 1 2 2 2
5003 1 1 1 6 6 1 1 1 1
5004 2 3 2 6 6 1 6 6 6
;
run;

%secondHandSmoke(out=work.ets_out, cchs_data=work.mock_cchs, nonSmokersOnly=TRUE)

proc print data=work.ets_out noobs;
  var ont_id smk_005 etsWorkSchool etsPublic etsVehicle etsAny exclude;
  title "secondHandSmoke output, nonSmokersOnly=TRUE (mock CCHS sample)";
run;

proc freq data=work.ets_out;
  tables etsAny*exclude / missing;
  title "etsAny x exclude cross-tab";
run;
