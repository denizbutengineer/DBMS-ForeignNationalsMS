#!/usr/bin/env python3
"""FNMS 5,000-person, deterministic, FK-consistent demo data generator.
Writes plain PostgreSQL SQL files for DbGate; Faker is needed ONLY to regenerate."""
import random, datetime as dt, collections, csv, os, zipfile
from pathlib import Path
from faker import Faker

OUT = Path(__file__).resolve().parent / 'FNMS_5000_SEEDS'
OUT.mkdir(parents=True, exist_ok=True)
RNG = random.Random(20261220)
TODAY = dt.date(2026, 12, 20)
Faker.seed(20261220)
def d(s): return dt.date.fromisoformat(s)
def rand_date(start, end):
    if end <= start: return start
    return start + dt.timedelta(days=RNG.randrange((end-start).days+1))
def qs(x):
    if x is None: return 'NULL'
    if isinstance(x,bool): return 'TRUE' if x else 'FALSE'
    if isinstance(x,int): return str(x)
    if isinstance(x,dt.datetime): return "'" + x.strftime('%Y-%m-%d %H:%M:%S%z') + "'"
    if isinstance(x,dt.date): return "'" + x.isoformat() + "'"
    return "'" + str(x).replace("'","''") + "'"
def append_rows(f, table, cols, rows, identity=False, chunk=300):
    if not rows: return
    suffix=' OVERRIDING SYSTEM VALUE' if identity else ''
    header='INSERT INTO '+table+' ('+', '.join(cols)+')'+suffix+' VALUES\n'
    for i in range(0,len(rows),chunk):
        batch=rows[i:i+chunk]
        f.write(header+',\n'.join('    ('+', '.join(map(qs,row))+')' for row in batch)+';\n\n')
def section(f,s): f.write('\n-- ==============================================================\n-- '+s+'\n-- ==============================================================\n\n')
def top(f, n):
    f.write("-- FNMS 5000-PERSON SYNTHETIC SEED | "+n+"\n-- PostgreSQL / DbGate | UTF-8 | deterministic as of 2026-12-20\n-- RUN IN NUMERICAL ORDER, ONLY AFTER THE OPTIONAL DESTRUCTIVE RESET.\n-- Tables use explicit identities and relationship FK references.\nBEGIN;\n\n")

COUNTRIES=[
('Syrian','ar_SA','Syria','SY',10),
('Iraqi','ar_SA','Iraq','IQ',8),
('Iranian','fa_IR','Iran','IR',9),
('Azerbaijani','az_AZ','Azerbaijan','AZ',10),
('Russian','ru_RU','Russia','RU',9),
('Ukrainian','uk_UA','Ukraine','UA',9),
('German','de_DE','Germany','DE',6),
('British','en_GB','United Kingdom','GB',5),
('French','fr_FR','France','FR',4),
('Egyptian','ar_SA','Egypt','EG',5),
('Chinese','zh_CN','China','CN',4),
('Indian','hi_IN','India','IN',5),
('Italian','it_IT','Italy','IT',3),
('Spanish','es_ES','Spain','ES',2),
('American','en_US','United States','US',3),
('Japanese','ja_JP','Japan','JP',2),
('South Korean','ko_KR','South Korea','KR',2),
('Afghan','fa_IR','Afghanistan','AF',5),
('Georgian','ka_GE','Georgia','GE',4),
('Pakistani','ur_PK','Pakistan','PK',3)
]
fakes={}
for _,locale,_,_,_ in COUNTRIES:
    if locale not in fakes:
        try: fakes[locale]=Faker(locale)
        except Exception: fakes[locale]=Faker('en_US')
def genname(fake,gender):
    try:
        if gender=='Male': first=fake.first_name_male()
        elif gender=='Female': first=fake.first_name_female()
        else: first=fake.first_name()
    except Exception: first=fake.first_name()
    try: last=fake.last_name()
    except Exception: last='Unknown'
    return first[:100], last[:100]
def choosecountry():
    return RNG.choices(COUNTRIES,weights=[a[4] for a in COUNTRIES],k=1)[0]

offices = [
(1,'Istanbul Migration Office','Istanbul','Fatih, Vatan Caddesi No: 12'),
(2,'Ankara Migration Office','Ankara','Cankaya, Ataturk Bulvari No: 45'),
(3,'Izmir Migration Office','Izmir','Konak, Cumhuriyet Bulvari No: 18'),
(4,'Antalya Migration Office','Antalya','Muratpasa, 100. Yil Bulvari No: 9'),
(5,'Bursa Migration Office','Bursa','Osmangazi, Ataturk Caddesi No: 27'),
(6,'Gaziantep Migration Office','Gaziantep','Sehitkamil, Inonu Caddesi No: 31'),
(7,'Edirne Migration Office','Edirne','Merkez, Talatpasa Caddesi No: 16'),
(8,'Hatay Migration Office','Hatay','Antakya, Cumhuriyet Mahallesi No: 10'),
(9,'Mugla Migration Office','Mugla','Mentese, Orhaniye Mahallesi No: 24'),
(10,'Trabzon Migration Office','Trabzon','Ortahisar, Kunduracilar Caddesi No: 6'),
(11,'Van Migration Office','Van','Ipekyolu, Cumhuriyet Caddesi No: 42'),
(12,'Konya Migration Office','Konya','Selcuklu, Alaaddin Bulvari No: 22')
]
permit_types=[
('Tourist Visa','Visa',90),('Transit Visa','Visa',30),
('Business Visa','Visa',180),('Short-Term Residence','Permit',365),
('Student Permit','Permit',365),('Work Permit','Permit',730),
('Family Permit','Permit',730),('Long-Term Residence','Permit',3650)
]
cities = [
('Istanbul','Fatih','34000'),('Istanbul','Besiktas','34300'),
('Istanbul','Kadikoy','34710'),('Izmir','Konak','35200'),
('Izmir','Bornova','35040'),('Izmir','Karsiyaka','35560'),
('Ankara','Cankaya','06690'),('Antalya','Muratpasa','07100'),
('Bursa','Nilufer','16120'),('Gaziantep','Sehitkamil','27500'),
('Mugla','Bodrum','48400'),('Edirne','Merkez','22020')
]
borders=['Istanbul Airport','Sabiha Gokcen Airport','Antalya Airport','Izmir Adnan Menderes Airport',
'Ankara Esenboga Airport','Kapikule Border Gate','Ipsala Border Gate','Habur Border Gate',
'Gurbulak Border Gate','Cilvegozu Border Gate','Dalaman Airport','Trabzon Airport']
permitted_types=[t[0] for t in permit_types]
type_max={t[0]:t[2] for t in permit_types}

staff = []
tr=Faker('tr_TR')
for id in range(1,61):
    gen=RNG.choice(['Male','Female'])
    first,last=genname(tr,gen)
    dept,role=RNG.choice([
      ('Border Control','Border Police'),
      ('Migration Office','Migration Officer'),
      ('Migration Office','Migration Officer'),
      ('IT','Admin'),('Migration Office','Official')])
    staff.append((id,first,last,dept,role,'!DEMO_DISABLED_LOGIN_HASH_'+str(id)))
border_staff = [x[0] for x in staff if x[4]=='Border Police']
if not border_staff: border_staff=[1]

foreigners=[]; persons={}
for fid in range(1,5001):
    nat,loc,origin,cc,_=choosecountry()
    gen=RNG.choices(['Male','Female','Other'],weights=[48,51,1],k=1)[0]
    first,last=genname(fakes[loc],gen)
    dob=rand_date(d('1940-01-01'),d('2018-06-01'))
    foreigners.append((fid,first,last,dob,nat,gen))
    persons[fid]={'nation':nat,'cc':cc,'origin':origin,'dob':dob}

documents=[]; own_doc=[]; docs_for_person=collections.defaultdict(list); doc_meta={};docid=0
for fid in range(1,5001):
    if RNG.random()>0.88: continue
    how_many=1 if RNG.random()<0.80 else (2 if RNG.random()<0.94 else 3)
    for j in range(how_many):
        docid += 1
        issued=rand_date(d('2012-01-01'),d('2025-09-01'))
        years=RNG.choices([5,10],[34,66])[0]
        expire=issued + dt.timedelta(days=years*365+2)
        if expire<TODAY:
            status=RNG.choices(['Expired','Valid'],[85,15])[0]
        else:
            status=RNG.choices(['Valid','Cancelled','Lost','Suspended'],[84,7,6,3])[0]
        doctype=RNG.choices(['Passport','Travel Document','Emergency Passport'],[86,12,2])[0]
        cc=persons[fid]['cc']
        sn=f'{cc}{docid:09d}FN'
        documents.append((docid,sn,doctype,issued,expire,persons[fid]['origin'],status))
        own_doc.append((docid,fid))
        doc_meta[docid]={'issued':issued,'expiry':expire,'status':status,'owner':fid}
        docs_for_person[fid].append(docid)

visa=[]; permit_link=[]; categorized=[]; vid=0
for fid in range(1,5001):
    if RNG.random()>0.76: continue
    n=RNG.choices([1,2,3],[74,23,3],k=1)[0]
    for z in range(n):
        vid += 1
        typ=RNG.choices(permitted_types,weights=[23,5,8,19,14,14,10,7],k=1)[0]
        maxdays=type_max[typ]
        scenario=RNG.choices(['active','expired','future'],[51,39,10],k=1)[0]
        if scenario=='active':
            # Ensure start <= TODAY <= end, with inclusive maximum duration.
            elapsed=RNG.randint(0,maxdays-1)
            begin=TODAY-dt.timedelta(days=elapsed)
            duration=RNG.randint(elapsed+1,maxdays)
            end=begin+dt.timedelta(days=duration-1)
            status=RNG.choices(['Valid','Revoked','Suspended'],[88,7,5])[0]
        elif scenario=='expired':
            duration=RNG.randint(1,maxdays)
            end=TODAY-dt.timedelta(days=RNG.randint(1,1500))
            begin=end-dt.timedelta(days=duration-1)
            status=RNG.choices(['Expired','Valid','Revoked'],[72,20,8])[0]
        else:
            duration=RNG.randint(1,maxdays)
            begin=TODAY+dt.timedelta(days=RNG.randint(1,180))
            end=begin+dt.timedelta(days=duration-1)
            status=RNG.choices(['Valid','Pending','Cancelled'],[72,21,7])[0]
        visa.append((vid,begin,end,status))
        permit_link.append((vid,fid))
        categorized.append((vid,typ))

residencies=[]
for fid in range(1,5001):
    if RNG.random()>0.56: continue
    cnt=1 if RNG.random()<0.79 else 2
    years=RNG.sample(range(2019,2027),cnt)
    for yr in years:
        begin=dt.date(yr,RNG.randint(1,12),RNG.randint(1,28))
        length=RNG.choice([90,180,365,730])
        end=begin+dt.timedelta(days=length-1)
        prov,district,postal=RNG.choice(cities)
        addr=f'{district} Mahallesi, {RNG.choice(["Gul","Ataturk","Cumhuriyet","Baris","Sevgi","Inonu"])} Sokak No: {RNG.randint(1,180)} Daire: {RNG.randint(1,20)}'
        residencies.append((fid,begin,addr,district,prov,postal,end))
# Dedup unlikely collisions but enforce composite PK
rd={}
for x in residencies: rd[(x[0],x[1])]=x
residencies=list(rd.values())

travel=[]; has_travel=[]; used_doc=[]; entries=[]; exits=[]; tid=0; open_people=set(); open_entry_dates={}; last_exit_dates={}
for fid in range(1,5001):
    ids=docs_for_person.get(fid,[])
    if not ids or RNG.random()>0.78: continue
    # Prefer documents with broad coverage for coherent historic travel
    did=max(ids,key=lambda x:(doc_meta[x]['expiry']-doc_meta[x]['issued']).days)
    meta=doc_meta[did]
    low=max(meta['issued']+dt.timedelta(days=70),d('2013-01-01'))
    high=min(meta['expiry']-dt.timedelta(days=3), TODAY-dt.timedelta(days=2))
    if (high-low).days<60: continue
    n=min(RNG.choices([1,2,3,4,5],[20,28,27,17,8],k=1)[0],max(1,(high-low).days//60))
    open_last=(meta['expiry']>TODAY+dt.timedelta(days=3) and
                meta['status']=='Valid' and RNG.random()<0.31)
    open_entry=None
    if open_last:
        open_lo=max(low, TODAY-dt.timedelta(days=150))
        open_hi=min(high, TODAY-dt.timedelta(days=1))
        if open_hi>open_lo:
            open_entry=rand_date(open_lo,open_hi)
        else: open_last=False
    if open_last and n>1:
        earlier_high=min(high,open_entry-dt.timedelta(days=70))
        if earlier_high < low: n=1
    if open_last:
        history_count=n-1
        history_high=min(high,open_entry-dt.timedelta(days=70))
    else:
        history_count=n
        history_high=high
    previous=[]
    if history_count>0:
        total=(history_high-low).days
        history_count=min(history_count, max(1,total//45))
        for i in range(history_count):
            # Stratified events avoid most overlapping visits
            lower=round((i+0.15)*total/history_count)
            upper=round((i+0.55)*total/history_count)
            offset=RNG.randint(lower,max(lower,upper))
            previous.append(low+dt.timedelta(days=offset))
        previous.sort()
    all_entries=previous+([open_entry] if open_last else [])
    for k,ent in enumerate(all_entries):
        is_open=(open_last and k==len(all_entries)-1)
        next_entry=all_entries[k+1] if k<len(all_entries)-1 else None
        if is_open:
            departure=None; exit_border=None
            open_people.add(fid)
            open_entry_dates[fid]=ent
        else:
            latest=meta['expiry']
            if next_entry: latest=min(latest,next_entry-dt.timedelta(days=1))
            else: latest=min(latest,TODAY-dt.timedelta(days=1))
            maxstay=min(45,(latest-ent).days)
            if maxstay<0: continue
            departure=ent+dt.timedelta(days=RNG.randint(0,maxstay))
            exit_border=RNG.choice(borders)
        tid += 1
        h1=RNG.randrange(24); m1=RNG.randrange(60)
        entry_ts=f"{ent.isoformat()} {h1:02d}:{m1:02d}:00+03"
        if departure:
            h2=RNG.randrange(24);m2=RNG.randrange(60)
            if departure==ent and (h2,m2)<(h1,m1):h2,m2=h1,m1
            exit_ts=f"{departure.isoformat()} {h2:02d}:{m2:02d}:00+03"
        else: exit_ts=None
        if departure: last_exit_dates[fid]=max(last_exit_dates.get(fid,departure),departure)
        entry_border=RNG.choice(borders)
        travel.append((tid,entry_ts,entry_border,exit_ts,exit_border))
        has_travel.append((tid,fid))
        used_doc.append((tid,did))
        entries.append((tid,RNG.choice(border_staff)))
        if departure:
            exits.append((tid,RNG.choice(border_staff)))

restrictions=[]; subjected=[]; rid=500000
for fid in range(1,5001):
    if RNG.random()>(0.13 if fid in open_people else 0.23):continue
    n=2 if RNG.random()<0.14 else 1
    for _ in range(n):
        rid+=1
        if fid in open_people:
            # Restrictions on open travellers must fit between their last
            # completed exit and the present open entry (never active at entry).
            latest_expiry=open_entry_dates[fid]-dt.timedelta(days=1)
            earliest=max(d('2018-01-01'),last_exit_dates.get(fid,d('2018-01-01'))+dt.timedelta(days=1))
            if earliest > latest_expiry:
                continue
            imposed=rand_date(earliest,latest_expiry)
            expiry=min(imposed+dt.timedelta(days=RNG.randint(1,150)),latest_expiry)
        else:
            # For people with historical travel, restrictions are imposed after
            # the final completed exit, so they never retroactively block entries.
            earliest=max(d('2018-01-01'),last_exit_dates.get(fid,d('2018-01-01'))+dt.timedelta(days=1))
            imposed=rand_date(min(earliest,TODAY-dt.timedelta(days=2)),TODAY-dt.timedelta(days=2))
            expiry=None if RNG.random()<0.17 else imposed+dt.timedelta(days=RNG.randint(40,1300))
        code=RNG.choice(['G-87','V-69','C-101','N-82','G-34','IN-12','V-84'])
        reason=RNG.choice([
            'Entry prohibition due to administrative decision',
            'Prior visa overstay; administrative restriction',
            'Travel document verification required',
            'Entry refusal recorded at border checkpoint',
            'Administrative review of legal stay conditions',
            'Security screening restriction'
        ])
        restrictions.append((rid,code,reason,imposed,expiry))
        subjected.append((rid,fid))

appointments=[]; apid=0
for fid in range(1,5001):
    if RNG.random()>0.68: continue
    n=RNG.choices([1,2,3],[73,23,4],k=1)[0]
    for _ in range(n):
        apid+=1
        date=rand_date(d('2025-06-01'),d('2027-05-31'))
        h=RNG.randrange(9,17)
        minute=RNG.choice([0,15,30,45])
        apt_ts=f'{date.isoformat()} {h:02d}:{minute:02d}:00+03'
        if date<TODAY:
            status=RNG.choices(['Completed','Cancelled','No Show'],[77,14,9],k=1)[0]
        else:
            status=RNG.choices(['Scheduled','Pending','Confirmed','Cancelled'],[55,22,20,3],k=1)[0]
        typ=RNG.choice(['Residence Application','Visa Review','Document Verification',
                        'Permit Renewal','Registration','Administrative Interview'])
        staffid=RNG.randint(1,60) if RNG.random()<0.68 else None
        office_id=RNG.randint(1,len(offices))
        appointments.append((apid,fid,staffid,office_id,apt_ts,typ,status))

updates=[]; update_seen=set()
for fid in range(1,5001):
    if RNG.random()<0.89:
        n=1 if RNG.random()<0.77 else 2
        for _ in range(n):
            sid=RNG.randint(1,60)
            tup=(sid,fid)
            if tup not in update_seen:
                updates.append(tup);update_seen.add(tup)

logs=[]
templates=[
    'SELECT * FROM API_INTERNAL.Foreigner_Summary WHERE Foreigner_ID = $1',
    'SELECT * FROM API_INTERNAL.Foreigner_Travel_History WHERE Foreigner_ID = $1',
    'SELECT * FROM API_INTERNAL.Active_Restrictions WHERE Foreigner_ID = $1',
    'SELECT * FROM API_INTERNAL.Appointment_Overview WHERE Appointment_ID = $1',
    'SELECT * FROM API_INTERNAL.Border_Checkpoint_Overview WHERE Foreigner_ID = $1',
    'CALL API_INTERNAL.Assign_Appointment_Staff($1, $2)',
    'CALL API_INTERNAL.Register_Border_Entry($1, $2, $3, $4, $5, NULL)',
    'SELECT * FROM API_INTERNAL.Operational_Statistics'
]
for sid in range(1,61):
    for seq in range(1,RNG.randint(12,35)):
        when=rand_date(d('2026-01-01'),TODAY)
        timestamp=f"{when.isoformat()} {RNG.randint(8,21):02d}:{RNG.randrange(60):02d}:00+03"
        logs.append((sid,seq,RNG.choice(templates),timestamp))

# Deterministic boundary cases: expiry today, tomorrow, yesterday, cancelled,
# permit start/end on today, and active restriction with expiry today.
no_travel_people=set(range(1,5001))-set(x[1] for x in has_travel)
doc_cases=[]
candidates=[(fid,docs_for_person[fid][0]) for fid in sorted(no_travel_people) if docs_for_person[fid]]
for tag,(fid,selected_doc),offset,status in zip(
    ['document_expires_today','document_expired_yesterday','document_cancelled_tomorrow'],
    candidates[:3],[0,-1,1],['Valid','Expired','Cancelled']):
    for i,row in enumerate(documents):
        if row[0]==selected_doc:
            expiry=TODAY+dt.timedelta(days=offset)
            issue=min(row[3],TODAY-dt.timedelta(days=365))
            documents[i]=(row[0],row[1],row[2],issue,expiry,row[5],status)
            doc_meta[selected_doc].update(issued=issue,expiry=expiry,status=status)
            doc_cases.append((tag,fid,selected_doc))
            break

permit_cases=[]
for i,tag in [(0,'permit_ends_today'),(1,'permit_starts_today')]:
    row=visa[i]
    typ=categorized[i][1]
    dur=min(45,type_max[typ])
    if i==0: begin,end=TODAY-dt.timedelta(days=dur-1),TODAY
    else: begin,end=TODAY,TODAY+dt.timedelta(days=dur-1)
    visa[i]=(row[0],begin,end,'Valid')
    permit_cases.append((tag,permit_link[i][1],row[0]))

restriction_cases=[]
for i,row in enumerate(restrictions):
    fid=subjected[i][1]
    if fid not in no_travel_people:continue
    if len(restriction_cases)==0:
        restrictions[i]=(row[0],row[1],row[2],TODAY-dt.timedelta(days=90),TODAY)
        restriction_cases.append(('restriction_expires_today',fid,row[0]))
    elif len(restriction_cases)==1:
        restrictions[i]=(row[0],row[1],row[2],TODAY-dt.timedelta(days=60),None)
        restriction_cases.append(('restriction_indefinite',fid,row[0]))
        break

scenarios=doc_cases+permit_cases+restriction_cases
(OUT/'BOUNDARY_TEST_CASES.txt').write_text(
    'Curated test cases for 2026-12-20; fields are label / Foreigner_ID / object_ID\n'
    + '\n'.join(f'{label}: Foreigner_ID={fid}, Related_ID={oid}' for label,fid,oid in scenarios)+'\n',
    encoding='utf-8')

# 01 base
with (OUT/'01_people_and_reference.sql').open('w',encoding='utf-8') as f:
    top(f,'PART 01: Permit types, employees, offices, 5000 foreigners')
    section(f,'PERMIT TYPES')
    append_rows(f,'ENTITY.Permit_Types',['Type_Name','Category','Max_Allowed_Days'],permit_types)
    section(f,'STAFF (logins deliberately disabled: test data only)')
    append_rows(f,'APP_INTERNAL.System_Users',['Staff_ID','First_Name','Last_Name','Department','Role','Password_Hash'],staff,identity=True)
    section(f,'OFFICES (fictional addresses, not official office locations)')
    append_rows(f,'ENTITY.Offices',['Office_ID','Office_Name','Province','Address'],offices,identity=True)
    section(f,'FOREIGNERS')
    append_rows(f,'ENTITY.Foreigners',['Foreigner_ID','First_Name','Last_Name','Date_of_Birth','Nationality','Gender'],foreigners,identity=True)
    f.write('COMMIT;\n')
# 02 documents permits residence
with (OUT/'02_documents_permits_residencies.sql').open('w',encoding='utf-8') as f:
    top(f,'PART 02: Travel documents, permits, residencies')
    section(f,'TRAVEL DOCUMENTS')
    append_rows(f,'ENTITY.Travel_Documents',['Document_ID','Serial_Number','Document_Type','Issued_Date','Expiration_Date','Issued_Country','Document_Status'],documents,identity=True)
    append_rows(f,'RELATION.Has_Travel_Document',['Document_ID','Foreigner_ID'],own_doc)
    section(f,'VISAS AND PERMITS')
    append_rows(f,'ENTITY.Visas_And_Permits',['Visa_Permit_ID','Valid_From','Valid_Until','Permit_Status'],visa,identity=True)
    append_rows(f,'RELATION.Has_Visa_Or_Permit',['Visa_Permit_ID','Foreigner_ID'],permit_link)
    append_rows(f,'RELATION.Categorized',['Visa_Permit_ID','Type_Name'],categorized)
    section(f,'RESIDENCIES')
    append_rows(f,'ENTITY.Residencies',['Foreigner_ID','Valid_From','Address','District','Province','Postal_Code','Residency_Valid_Until'],residencies)
    f.write('COMMIT;\n')
# 03 travel and restrictions
with (OUT/'03_travel_and_restrictions.sql').open('w',encoding='utf-8') as f:
    top(f,'PART 03: Travel cycles with mandatory entry officer / optional exit officer')
    section(f,'TRAVEL RECORDS + OWNERSHIP + DOCUMENT + OFFICERS')
    append_rows(f,'ENTITY.Travel_Records',['Travel_Record_ID','Entry_Date_Time','Entered_Border_Line','Exit_Date_Time','Exit_Border_Line'],travel,identity=True)
    append_rows(f,'RELATION.Has_Travel_Record',['Travel_Record_ID','Foreigner_ID'],has_travel)
    append_rows(f,'RELATION.Used_In_Travel',['Travel_Record_ID','Document_ID'],used_doc)
    append_rows(f,'RELATION.Records_Entry',['Travel_Record_ID','Staff_ID'],entries)
    append_rows(f,'RELATION.Records_Exit',['Travel_Record_ID','Staff_ID'],exits)
    section(f,'RESTRICTIONS')
    append_rows(f,'ENTITY.Restrictions',['Restriction_Decision_No','Restriction_Code','Reason','Imposed_Date','Expiry_Date'],restrictions)
    append_rows(f,'RELATION.Subjected_To',['Restriction_Decision_No','Foreigner_ID'],subjected)
    f.write('COMMIT;\n')
# 04 appointments updates logs
with (OUT/'04_appointments_audit_sequences.sql').open('w',encoding='utf-8') as f:
    top(f,'PART 04: Appointments, staff updates, demo audit and identity sequence sync')
    section(f,'APPOINTMENTS')
    append_rows(f,'ENTITY.Appointments',['Appointment_ID','Foreigner_ID','Staff_ID','Office_ID','Appointment_Date_Time','Appointment_Type','Appointment_Status'],appointments,identity=True)
    section(f,'UPDATES RELATIONSHIP')
    append_rows(f,'RELATION.Updates',['Staff_ID','Foreigner_ID'],updates)
    section(f,'DEMO QUERY LOGS (sanitized statement templates ONLY)')
    append_rows(f,'APP_INTERNAL.System_Query_Logs',['Staff_ID','Query_Sequence_No','Executed_SQL_Query','Execution_Timestamp'],logs)
    section(f,'REPAIR IDENTITY SEQUENCES AFTER EXPLICIT OVERRIDING SYSTEM VALUE INSERTS')
    for tab,col in [('entity.foreigners','foreigner_id'),
        ('entity.travel_documents','document_id'),('entity.travel_records','travel_record_id'),
        ('entity.visas_and_permits','visa_permit_id'),('entity.appointments','appointment_id'),
        ('entity.offices','office_id'),('app_internal.system_users','staff_id')]:
        f.write(f"SELECT setval(pg_get_serial_sequence('{tab}', '{col}'), (SELECT MAX({col}) FROM {tab}), true);\n")
    f.write('\nCOMMIT;\n')

# 00 reset (+ compatibility lift old 18-table to 20-table)
reset=r"""-- FNMS 5000 DATASET | EXPLICIT DESTRUCTIVE RESET
-- WARNING: DELETE ALL CURRENT DATA IN ALL 20 FNMS TABLES, INCLUDING AUDIT LOGS.
-- BACK UP THE DATABASE BEFORE RUNNING THIS FILE.
-- Run once on a dedicated demonstration database, then execute parts 01..04.
--
-- Compatibility: older project schema may lack Offices/Appointment.Office_ID.
BEGIN;

CREATE TABLE IF NOT EXISTS ENTITY.Offices (
    Office_ID BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Office_Name VARCHAR(100) NOT NULL,
    Province VARCHAR(100) NOT NULL,
    Address VARCHAR(100) NOT NULL
);

ALTER TABLE ENTITY.Appointments
    ADD COLUMN IF NOT EXISTS Office_ID BIGINT;

DO $$
BEGIN
    IF NOT EXISTS (
       SELECT 1 FROM pg_constraint
       WHERE conrelid = 'entity.appointments'::regclass
         AND contype = 'f'
         AND confrelid = 'entity.offices'::regclass
    ) THEN
        ALTER TABLE ENTITY.Appointments
            ADD CONSTRAINT fk_appointments_office
            FOREIGN KEY (Office_ID) REFERENCES ENTITY.Offices(Office_ID);
    END IF;
END;
$$;

-- List both sides of every FK; no CASCADE outside declared FNMS tables.
TRUNCATE TABLE
    RELATION.Records_Exit,
    RELATION.Records_Entry,
    RELATION.Used_In_Travel,
    RELATION.Has_Travel_Record,
    RELATION.Has_Travel_Document,
    RELATION.Subjected_To,
    RELATION.Categorized,
    RELATION.Has_Visa_Or_Permit,
    RELATION.Updates,
    APP_INTERNAL.System_Query_Logs,
    ENTITY.Appointments,
    ENTITY.Residencies,
    ENTITY.Restrictions,
    ENTITY.Travel_Records,
    ENTITY.Travel_Documents,
    ENTITY.Visas_And_Permits,
    ENTITY.Permit_Types,
    ENTITY.Offices,
    ENTITY.Foreigners,
    APP_INTERNAL.System_Users
RESTART IDENTITY;

ALTER TABLE ENTITY.Appointments
    ALTER COLUMN Office_ID SET NOT NULL;

COMMIT;
"""
(OUT/'00_RESET_DEMO_DATA_DESTRUCTIVE.sql').write_text(reset,encoding='utf-8')

# QA detailed: assertions stored in DO block, report counts, FK ownership consistency
verification=r"""-- FNMS 5000 DATASET | VERIFICATION (read-only)
SELECT 'foreigners' AS dataset, COUNT(*) AS records FROM ENTITY.Foreigners
UNION ALL SELECT 'staff', COUNT(*) FROM APP_INTERNAL.System_Users
UNION ALL SELECT 'offices', COUNT(*) FROM ENTITY.Offices
UNION ALL SELECT 'travel_documents', COUNT(*) FROM ENTITY.Travel_Documents
UNION ALL SELECT 'has_travel_document', COUNT(*) FROM RELATION.Has_Travel_Document
UNION ALL SELECT 'travel_records', COUNT(*) FROM ENTITY.Travel_Records
UNION ALL SELECT 'has_travel_record', COUNT(*) FROM RELATION.Has_Travel_Record
UNION ALL SELECT 'used_in_travel', COUNT(*) FROM RELATION.Used_In_Travel
UNION ALL SELECT 'records_entry', COUNT(*) FROM RELATION.Records_Entry
UNION ALL SELECT 'records_exit', COUNT(*) FROM RELATION.Records_Exit
UNION ALL SELECT 'visas_and_permits', COUNT(*) FROM ENTITY.Visas_And_Permits
UNION ALL SELECT 'categorized', COUNT(*) FROM RELATION.Categorized
UNION ALL SELECT 'has_visa_or_permit', COUNT(*) FROM RELATION.Has_Visa_Or_Permit
UNION ALL SELECT 'restrictions', COUNT(*) FROM ENTITY.Restrictions
UNION ALL SELECT 'subjected_to', COUNT(*) FROM RELATION.Subjected_To
UNION ALL SELECT 'residencies', COUNT(*) FROM ENTITY.Residencies
UNION ALL SELECT 'appointments', COUNT(*) FROM ENTITY.Appointments
UNION ALL SELECT 'updates', COUNT(*) FROM RELATION.Updates
UNION ALL SELECT 'query_logs', COUNT(*) FROM APP_INTERNAL.System_Query_Logs
ORDER BY dataset;

-- Officially present foreign nationals (entry with no exit)
SELECT COUNT(DISTINCT AHasTravel.Foreigner_ID) AS Currently_Present
FROM RELATION.Records_Entry AS AEntry
INNER JOIN RELATION.Has_Travel_Record AS AHasTravel
    ON AHasTravel.Travel_Record_ID = AEntry.Travel_Record_ID
LEFT JOIN RELATION.Records_Exit AS AExit
    ON AExit.Travel_Record_ID = AEntry.Travel_Record_ID
WHERE AExit.Travel_Record_ID IS NULL;

-- Document owner must match travel record owner: EXPECT 0.
SELECT COUNT(*) AS Ownership_Mismatches
FROM RELATION.Used_In_Travel AS AUsed
JOIN RELATION.Has_Travel_Record AS ATravelOwner
    ON ATravelOwner.Travel_Record_ID = AUsed.Travel_Record_ID
JOIN RELATION.Has_Travel_Document AS ADocumentOwner
    ON ADocumentOwner.Document_ID = AUsed.Document_ID
WHERE ATravelOwner.Foreigner_ID <> ADocumentOwner.Foreigner_ID;

-- A person should have at most one unfinished official journey: EXPECT 0.
SELECT COUNT(*) AS People_With_Multiple_Open_Entries
FROM (
  SELECT AHasTravel.Foreigner_ID
  FROM RELATION.Records_Entry AS AEntry
  INNER JOIN RELATION.Has_Travel_Record AS AHasTravel
      ON AEntry.Travel_Record_ID = AHasTravel.Travel_Record_ID
  LEFT JOIN RELATION.Records_Exit AS AExit
      ON AEntry.Travel_Record_ID = AExit.Travel_Record_ID
  WHERE AExit.Travel_Record_ID IS NULL
  GROUP BY AHasTravel.Foreigner_ID
  HAVING COUNT(*) > 1
) AS AInvalid;

-- Mismatch between exit relationship and stored exit timestamp: EXPECT 0.
SELECT COUNT(*) AS Exit_Record_Timestamp_Mismatches
FROM ENTITY.Travel_Records AS ATravel
LEFT JOIN RELATION.Records_Exit AS AExit
    ON ATravel.Travel_Record_ID = AExit.Travel_Record_ID
WHERE (ATravel.Exit_Date_Time IS NULL) <> (AExit.Travel_Record_ID IS NULL);

-- Permit duration must not exceed category's maximum: EXPECT 0.
SELECT COUNT(*) AS Invalid_Permit_Durations
FROM ENTITY.Visas_And_Permits AS APermit
JOIN RELATION.Categorized AS ACategorized
    ON APermit.Visa_Permit_ID = ACategorized.Visa_Permit_ID
JOIN ENTITY.Permit_Types AS AType
    ON ACategorized.Type_Name = AType.Type_Name
WHERE APermit.Valid_Until - APermit.Valid_From + 1 > AType.Max_Allowed_Days;

-- Illustrative status distributions.
SELECT Document_Status, COUNT(*) FROM ENTITY.Travel_Documents GROUP BY Document_Status ORDER BY 1;
SELECT Permit_Status, COUNT(*) FROM ENTITY.Visas_And_Permits GROUP BY Permit_Status ORDER BY 1;
SELECT Appointment_Status, COUNT(*) FROM ENTITY.Appointments GROUP BY Appointment_Status ORDER BY 1;
"""
(OUT/'05_VERIFY_READ_ONLY.sql').write_text(verification,encoding='utf-8')

counts={
 'Foreigners':len(foreigners),'Staff':len(staff),'Offices':len(offices),'Permit_Types':len(permit_types),
 'Travel_Documents':len(documents),'Has_Travel_Document':len(own_doc),
 'Visas_And_Permits':len(visa),'Has_Visa_Or_Permit':len(permit_link),'Categorized':len(categorized),
 'Residencies':len(residencies),'Travel_Records':len(travel),'Has_Travel_Record':len(has_travel),
 'Used_In_Travel':len(used_doc),'Records_Entry':len(entries),'Records_Exit':len(exits),
 'Restrictions':len(restrictions),'Subjected_To':len(subjected),'Appointments':len(appointments),
 'Updates':len(updates),'System_Query_Logs':len(logs),'Currently_Present':len(open_people)
}
(OUT/'ROW_COUNTS.txt').write_text('\n'.join(f'{name}: {num}' for name,num in counts.items())+'\n',encoding='utf-8')
readme=f"""FNMS 5000-FOREIGNER DATABASE SEED PACKAGE
===========================================
As-of seed date: 2026-12-20 (YYYY-MM-DD)
Encoding: UTF-8. All names and records are synthetic.
Format: PostgreSQL SQL scripts; no extensions, CSV import or psql meta-commands required.

IMPORTANT:
- Files target the 20-table FNMS schema (includes ENTITY.Offices and ENTITY.Appointments.Office_ID).
- The included 00 reset file will permanently TRUNCATE YOUR CURRENT DATA.
  It is designed for a disposable DEMO database only. Back up first.
- Do NOT run on production or on a database with records that must be preserved.
- The 00 file also upgrades an older 18-table schema by introducing Offices
  and a mandatory Appointments.Office_ID FK (if missing).
- Current app staff passwords in this package are explicitly DISABLED placeholders.
  Seeded staff identities are NOT usable as real login credentials.
- Office addresses, identity records and SQL logs are fictional demo data.

DBGate RUN ORDER
================
00_RESET_DEMO_DATA_DESTRUCTIVE.sql      (after backup; once)
01_people_and_reference.sql
02_documents_permits_residencies.sql
03_travel_and_restrictions.sql
04_appointments_audit_sequences.sql
05_VERIFY_READ_ONLY.sql

Every part 01..04 uses its own BEGIN/COMMIT. Run the scripts in order.
If interrupted, rerun the reset before re-running data scripts to avoid duplicate keys.
Parts explicitly use identity values so FK mapping is reproducible;
part 04 syncs identity sequences so later API procedures can INSERT default IDs.

DATA DESIGN
===========
- Exactly 5000 people, with varied nationality-consistent Unicode Faker names.
- Travel cycles include official Records_Entry and Records_Exit links.
- Each travel document used by a travel record belongs to the same foreigner.
- Open journeys have Entry but no Exit; CLOSED journeys have both.
- At most one open journey per foreigner.
- Documents include valid, expired, cancelled, lost and suspended states.
- Visas/permits do not exceed their Permit_Types.Max_Allowed_Days.
- Restrictions include expired, active, and indefinite (NULL expiry) cases.
- Residency history includes multiple records for some people.
- Appointments include past/future and assigned/unassigned staff.
- Audit logs contain harmless statement templates, NOT real sensitive SQL parameters.
- Names, addresses, dates, etc. are synthetic, for software testing only.

ROWS
====
"""+'\n'.join(f'  {key:29} {value:>8,}' for key,value in counts.items())+"""

NOTE ON OLD SCHEMA
==================
If your actual schema differs from the project 20-table model, e.g. custom
additional CHECK constraints, the data scripts may require small adaptations.
The 00 file handles only the known missing Offices/Office_ID migration, not
arbitrary future schema changes. No real live PostgreSQL instance was executed
by the generator; 05 performs integrity validation after importing.

For application-derived views, run your previously prepared API_INTERNAL view
definitions separately. Never infer that seed success proves view/routine success.
"""
(OUT/'README.txt').write_text(readme,encoding='utf-8')
print(counts)
print('Created:',[(p.name,p.stat().st_size) for p in OUT.iterdir()])
