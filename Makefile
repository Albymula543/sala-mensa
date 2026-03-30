#include "ipc_utils.h"

void error_exit(const char *msg) {
    perror(msg);
    exit(EXIT_FAILURE);
}

/* === MEMORIA CONDIVISA POSIX === */

ShmData* crea_shm(void) {
    int fd = shm_open(SHM_NAME, O_CREAT | O_RDWR, 0666);
    if (fd == -1) error_exit("shm_open create");
    
    if (ftruncate(fd, sizeof(ShmData)) == -1) 
        error_exit("ftruncate");
    
    ShmData *shm = mmap(NULL, sizeof(ShmData), PROT_READ | PROT_WRITE, 
                        MAP_SHARED, fd, 0);
    if (shm == MAP_FAILED) error_exit("mmap");
    
    close(fd);
    memset(shm, 0, sizeof(ShmData));
    return shm;
}

ShmData* apri_shm(void) {
    int fd = shm_open(SHM_NAME, O_RDWR, 0666);
    if (fd == -1) error_exit("shm_open open");
    
    ShmData *shm = mmap(NULL, sizeof(ShmData), PROT_READ | PROT_WRITE,
                        MAP_SHARED, fd, 0);
    if (shm == MAP_FAILED) error_exit("mmap");
    
    close(fd);
    return shm;
}

void chiudi_shm(ShmData *shm) {
    if (munmap(shm, sizeof(ShmData)) == -1)
        perror("munmap");
}

void distruggi_shm(void) {
    if (shm_unlink(SHM_NAME) == -1)
        perror("shm_unlink");
}

/* === SEMAFORI POSIX === */

sem_t* crea_sem(const char *name, int value) {
    sem_t *sem = sem_open(name, O_CREAT, 0666, value);
    if (sem == SEM_FAILED) error_exit("sem_open create");
    return sem;
}

sem_t* apri_sem(const char *name) {
    sem_t *sem = sem_open(name, 0);
    if (sem == SEM_FAILED) error_exit("sem_open");
    return sem;
}

void chiudi_sem(sem_t *sem) {
    if (sem_close(sem) == -1)
        perror("sem_close");
}

void distruggi_sem(const char *name) {
    if (sem_unlink(name) == -1)
        perror("sem_unlink");
}

void distruggi_tutti_sem(void) {
    distruggi_sem(SEM_MUTEX);
    distruggi_sem(SEM_INIT);
    distruggi_sem(SEM_PRIMI);
    distruggi_sem(SEM_SECONDI);
    distruggi_sem(SEM_COFFEE);
    distruggi_sem(SEM_CASSA);
    distruggi_sem(SEM_TAVOLI);
}

/* === MESSAGE QUEUE SYSTEM V === */

int crea_msg_queue(void) {
    int msgid = msgget(MSG_KEY, IPC_CREAT | IPC_EXCL | 0666);
    if (msgid == -1) error_exit("msgget create");
    return msgid;
}

int apri_msg_queue(void) {
    int msgid = msgget(MSG_KEY, 0666);
    if (msgid == -1) error_exit("msgget open");
    return msgid;
}

void distruggi_msg_queue(int msgid) {
    if (msgctl(msgid, IPC_RMID, NULL) == -1)
        perror("msgctl IPC_RMID");
}

/* === CONFIGURAZIONE === */

int carica_config(const char *filename, Config *cfg) {
    FILE *fp = fopen(filename, "r");
    if (!fp) return -1;
    
    char line[256];
    while (fgets(line, sizeof(line), fp)) {
        if (line[0] == '#' || line[0] == '\n') continue;
        
        char key[128], value[128];
        if (sscanf(line, "%127[^=]=%127s", key, value) == 2) {
            if (strcmp(key, "SIM_DURATION") == 0) cfg->sim_duration = atoi(value);
            else if (strcmp(key, "NOF_WORKERS") == 0) cfg->nof_workers = atoi(value);
            else if (strcmp(key, "NOF_USERS") == 0) cfg->nof_users = atoi(value);
            else if (strcmp(key, "NOF_WK_SEATS_PRIMI") == 0) cfg->nof_wk_seats_primi = atoi(value);
            else if (strcmp(key, "NOF_WK_SEATS_SECONDI") == 0) cfg->nof_wk_seats_secondi = atoi(value);
            else if (strcmp(key, "NOF_WK_SEATS_COFFEE") == 0) cfg->nof_wk_seats_coffee = atoi(value);
            else if (strcmp(key, "NOF_WK_SEATS_CASSA") == 0) cfg->nof_wk_seats_cassa = atoi(value);
            else if (strcmp(key, "NOF_TABLE_SEATS") == 0) cfg->nof_table_seats = atoi(value);
            else if (strcmp(key, "AVG_SRVC_PRIMI") == 0) cfg->avg_srvc_primi = atoi(value);
            else if (strcmp(key, "AVG_SRVC_MAIN_COURSE") == 0) cfg->avg_srvc_main_course = atoi(value);
            else if (strcmp(key, "AVG_SRVC_COFFEE") == 0) cfg->avg_srvc_coffee = atoi(value);
            else if (strcmp(key, "AVG_SRVC_CASSA") == 0) cfg->avg_srvc_cassa = atoi(value);
            else if (strcmp(key, "AVG_REFILL_PRIMI") == 0) cfg->avg_refill_primi = atoi(value);
            else if (strcmp(key, "AVG_REFILL_SECONDI") == 0) cfg->avg_refill_secondi = atoi(value);
            else if (strcmp(key, "MAX_PORZIONI_PRIMI") == 0) cfg->max_porzioni_primi = atoi(value);
            else if (strcmp(key, "MAX_PORZIONI_SECONDI") == 0) cfg->max_porzioni_secondi = atoi(value);
            else if (strcmp(key, "PRICE_PRIMI") == 0) cfg->price_primi = atof(value);
            else if (strcmp(key, "PRICE_SECONDI") == 0) cfg->price_secondi = atof(value);
            else if (strcmp(key, "PRICE_COFFEE") == 0) cfg->price_coffee = atof(value);
            else if (strcmp(key, "NOF_PAUSE") == 0) cfg->nof_pause = atoi(value);
            else if (strcmp(key, "OVERLOAD_THRESHOLD") == 0) cfg->overload_threshold = atoi(value);
            else if (strcmp(key, "N_NANO_SECS") == 0) cfg->n_nano_secs = atol(value);
        }
    }
    fclose(fp);
    return 0;
}

int carica_menu(const char *filename, Menu *menu) {
    FILE *fp = fopen(filename, "r");
    if (!fp) return -1;
    
    char line[256];
    int idx_primi = 0, idx_secondi = 0, idx_coffee = 0;
    
    while (fgets(line, sizeof(line), fp)) {
        if (line[0] == '#' || line[0] == '\n') continue;
        
        char tipo[32], nome[MAX_NOME];
        if (sscanf(line, "%31[^:]:%63[^\n]", tipo, nome) == 2) {
            if (strcmp(tipo, "PRIMO") == 0 && idx_primi < MAX_TIPI_PRIMI) {
                strncpy(menu->primi[idx_primi].nome, nome, MAX_NOME - 1);
                menu->primi[idx_primi].disponibile = 1;
                idx_primi++;
            } else if (strcmp(tipo, "SECONDO") == 0 && idx_secondi < MAX_TIPI_SECONDI) {
                strncpy(menu->secondi[idx_secondi].nome, nome, MAX_NOME - 1);
                menu->secondi[idx_secondi].disponibile = 1;
                idx_secondi++;
            } else if (strcmp(tipo, "COFFEE") == 0 && idx_coffee < MAX_TIPI_COFFEE) {
                strncpy(menu->coffee[idx_coffee].nome, nome, MAX_NOME - 1);
                menu->coffee[idx_coffee].disponibile = 1;
                idx_coffee++;
            }
        }
    }
    fclose(fp);
    return 0;
}

/* === UTILITY === */

void simula_servizio(int avg_time, int percentuale, long n_nano) {
    int tempo = tempo_casuale(avg_time, percentuale);
    struct timespec ts = {0, tempo * n_nano};
    nanosleep(&ts, NULL);
}

int tempo_casuale(int avg, int percentuale) {
    int variazione = (avg * percentuale) / 100;
    return avg - variazione + (rand() % (2 * variazione + 1));
}

void reset_stats_giorno(ShmData *shm) {
    shm->utenti_serviti_oggi = 0;
    shm->utenti_non_serviti_oggi = 0;
    shm->ricavo_oggi = 0.0;
    shm->operatori_attivi_oggi = 0;
    shm->pause_oggi = 0;
    for (int i = 0; i < NUM_STAZIONI; i++) {
        shm->piatti_distribuiti_oggi[i] = 0;
        shm->piatti_avanzati_oggi[i] = 0;
        shm->tempo_attesa_oggi[i] = 0.0;
        shm->num_attese_oggi[i] = 0;
    }
}

void stampa_stats_giorno(ShmData *shm, int giorno, Config *cfg) {
    (void)cfg;
   
    printf("\n========== STATISTICHE GIORNO %d ==========\n", giorno);
   
    /* UTENTI */
    printf("Utenti serviti: %d\n", shm->utenti_serviti_oggi);
    printf("Utenti non serviti: %d\n", shm->utenti_non_serviti_oggi);
   
    /* RICAVO */
    printf("Ricavo giornaliero: %.2f€\n", shm->ricavo_oggi);
   
    /* OPERATORI */
    
    printf("Operatori attivi: %d\n", shm->operatori_attivi_giornata);
    printf("Pause effettuate: %d\n", shm->pause_oggi);
   
    /* PIATTI DISTRIBUITI E AVANZATI */
    printf("\nPiatti distribuiti per tipo:\n");
    printf("  PRIMI: %d (avanzati: %d)\n",
           shm->piatti_distribuiti_oggi[STAZ_PRIMI],
           shm->piatti_avanzati_oggi[STAZ_PRIMI]);
    printf("  SECONDI: %d (avanzati: %d)\n",
           shm->piatti_distribuiti_oggi[STAZ_SECONDI],
           shm->piatti_avanzati_oggi[STAZ_SECONDI]);
    printf("  COFFEE: %d\n", shm->piatti_distribuiti_oggi[STAZ_COFFEE]);
   
    int tot_distribuiti = shm->piatti_distribuiti_oggi[STAZ_PRIMI] +
                          shm->piatti_distribuiti_oggi[STAZ_SECONDI] +
                          shm->piatti_distribuiti_oggi[STAZ_COFFEE];
    int tot_avanzati = shm->piatti_avanzati_oggi[STAZ_PRIMI] +
                       shm->piatti_avanzati_oggi[STAZ_SECONDI];
    printf("Piatti distribuiti totali: %d\n", tot_distribuiti);
    printf("Piatti avanzati totali: %d\n", tot_avanzati);
   
    /* TEMPI ATTESA PER STAZIONE */
    printf("\nTempo medio attesa per stazione:\n");
    const char *nomi[] = {"PRIMI", "SECONDI", "COFFEE", "CASSA"};
    double tempo_complessivo = 0.0;
    int attese_complessive = 0;
   
    for (int i = 0; i < NUM_STAZIONI; i++) {
        double media = shm->num_attese_oggi[i] > 0 ?
            shm->tempo_attesa_oggi[i] / shm->num_attese_oggi[i] : 0.0;
        printf("  %s: %.1f min\n", nomi[i], media);
       
        tempo_complessivo += shm->tempo_attesa_oggi[i];
        attese_complessive += shm->num_attese_oggi[i];
    }
   
    /* TEMPO MEDIO COMPLESSIVO */
    double media_complessiva = attese_complessive > 0 ?
        tempo_complessivo / attese_complessive : 0.0;
    printf("Tempo medio attesa complessivo: %.1f min\n", media_complessiva);
   
    printf("==========================================\n");
}

void stampa_stats_finali(ShmData *shm, Config *cfg) {
    (void)cfg;
    int giorni = shm->giorno_corrente;
   
    printf("\n========== STATISTICHE FINALI SIMULAZIONE ==========\n");
    printf("Durata: %d giorni\n", giorni);
    printf("Causa terminazione: %s\n\n",
           shm->causa_terminazione == 0 ? "TIMEOUT" : "OVERLOAD");
   
    /* ===== UTENTI ===== */
    printf("--- UTENTI ---\n");
    printf("Serviti totali: %d\n", shm->utenti_serviti_tot);
    printf("Serviti media/giorno: %.1f\n",
           (double)shm->utenti_serviti_tot / giorni);
    printf("Non serviti totali: %d\n", shm->utenti_non_serviti_tot);
    printf("Non serviti media/giorno: %.1f\n\n",
           (double)shm->utenti_non_serviti_tot / giorni);
   
    /* ===== PIATTI DISTRIBUITI ===== */
    printf("--- PIATTI DISTRIBUITI ---\n");
   
    printf("PRIMI:\n");
    printf("  Totali: %d\n", shm->piatti_distribuiti_tot[STAZ_PRIMI]);
    printf("  Media/giorno: %.1f\n",
           (double)shm->piatti_distribuiti_tot[STAZ_PRIMI] / giorni);
   
    printf("SECONDI:\n");
    printf("  Totali: %d\n", shm->piatti_distribuiti_tot[STAZ_SECONDI]);
    printf("  Media/giorno: %.1f\n",
           (double)shm->piatti_distribuiti_tot[STAZ_SECONDI] / giorni);
   
    printf("COFFEE:\n");
    printf("  Totali: %d\n", shm->piatti_distribuiti_tot[STAZ_COFFEE]);
    printf("  Media/giorno: %.1f\n",
           (double)shm->piatti_distribuiti_tot[STAZ_COFFEE] / giorni);
   
    int tot_distribuiti = shm->piatti_distribuiti_tot[STAZ_PRIMI] +
                          shm->piatti_distribuiti_tot[STAZ_SECONDI] +
                          shm->piatti_distribuiti_tot[STAZ_COFFEE];
    printf("TOTALI distribuiti: %d\n", tot_distribuiti);
    printf("TOTALI media/giorno: %.1f\n\n", (double)tot_distribuiti / giorni);
   
    /* ===== PIATTI AVANZATI ===== */
    printf("--- PIATTI AVANZATI ---\n");
   
    printf("PRIMI:\n");
    printf("  Totali: %d\n", shm->piatti_avanzati_tot[STAZ_PRIMI]);
    printf("  Media/giorno: %.1f\n",
           (double)shm->piatti_avanzati_tot[STAZ_PRIMI] / giorni);
   
    printf("SECONDI:\n");
    printf("  Totali: %d\n", shm->piatti_avanzati_tot[STAZ_SECONDI]);
    printf("  Media/giorno: %.1f\n",
           (double)shm->piatti_avanzati_tot[STAZ_SECONDI] / giorni);
   
    int tot_avanzati = shm->piatti_avanzati_tot[STAZ_PRIMI] +
                       shm->piatti_avanzati_tot[STAZ_SECONDI];
    printf("TOTALI avanzati: %d\n", tot_avanzati);
    printf("TOTALI media/giorno: %.1f\n\n", (double)tot_avanzati / giorni);
   
    /* ===== TEMPI ATTESA ===== */
    printf("--- TEMPI ATTESA MEDI ---\n");
    const char *nomi[] = {"PRIMI", "SECONDI", "COFFEE", "CASSA"};
    double tempo_tot = 0.0;
    int attese_tot = 0;
   
    printf("Per stazione:\n");
    for (int i = 0; i < NUM_STAZIONI; i++) {
        double media = shm->num_attese_tot[i] > 0 ?
            shm->tempo_attesa_tot[i] / shm->num_attese_tot[i] : 0.0;
        printf("  %s: %.1f min\n", nomi[i], media);
       
        tempo_tot += shm->tempo_attesa_tot[i];
        attese_tot += shm->num_attese_tot[i];
    }
   
    double media_complessiva = attese_tot > 0 ?
        tempo_tot / attese_tot : 0.0;
    printf("Complessivo: %.1f min\n\n", media_complessiva);
   
    /* ===== OPERATORI ===== */
    printf("--- OPERATORI ---\n");
    
    printf("Operatori attivi totali: %d\n", shm->operatori_attivi_tot);
    printf("Pause totali: %d\n", shm->pause_tot);
    printf("Pause medie/giorno: %.1f\n\n", (double)shm->pause_tot / giorni);
   
    /* ===== RICAVI ===== */
    printf("--- RICAVI ---\n");
    printf("Ricavo totale: %.2f€\n", shm->ricavo_tot);
    printf("Ricavo medio/giorno: %.2f€\n", shm->ricavo_tot / giorni);
   
    printf("====================================================\n");
}
