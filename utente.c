#include "common.h"
#include "ipc_utils.h"

int main(int argc, char *argv[]) {
    /* RICEVE SOLO ID (non tipo stazione!) */
    if (argc != 2) {
        fprintf(stderr, "Uso: %s <id_operatore>\n", argv[0]);
        fflush(stdout);
        exit(EXIT_FAILURE);
    }
   
    int mio_id = atoi(argv[1]);
    srand(time(NULL) ^ getpid());
   
    /* Apri IPC */
    ShmData *shm = apri_shm();
    int msgid = apri_msg_queue();
    sem_t *sem_mutex = apri_sem(SEM_MUTEX);
    sem_t *sem_init = apri_sem(SEM_INIT);
   
    /* Apri TUTTI i semafori stazione (potrebbero servire tutti nei vari giorni) */
    sem_t *sem_primi = apri_sem(SEM_PRIMI);
    sem_t *sem_secondi = apri_sem(SEM_SECONDI);
    sem_t *sem_coffee = apri_sem(SEM_COFFEE);
   
    /* Array semafori per accesso facile */
    sem_t *sem_stazioni[3] = {sem_primi, sem_secondi, sem_coffee};
    
   
    /* Segnala pronto */
    sem_post(sem_init);
   
    /* Carica config */
    Config cfg;
    if (carica_config("config.conf", &cfg) < 0)
        error_exit("carica_config");
   
    /* Variabili di stato */
    TipoStazione stazione_attuale = -1;
    sem_t *sem_attuale = NULL;
    int ho_postazione = 0;
    int pause_fatte = 0;
    int serviti = 0;
   
    
    /* ===== LOOP PRINCIPALE ===== */
    while (1) {
        /* Controlla terminazione simulazione */
        sem_wait(sem_mutex);
        if (!shm->simulazione_attiva) {
            sem_post(sem_mutex);
            
            break;
        }
        int fine_giornata = shm->fine_giornata;
        int assegnazioni_pronte = shm->assegnazioni_pronte;
        
        sem_post(sem_mutex);
       
        /* ===== FINE GIORNATA: Rilascia postazione ===== */
        if (fine_giornata && ho_postazione) {
            
            /* RILASCIA SEMAFORO STAZIONE */
            sem_post(sem_attuale);
           
            /* Aggiorna contatori */
            sem_wait(sem_mutex);
            shm->operatori_attivi_stazione[stazione_attuale]--;
            sem_post(sem_mutex);
           
            /* Reset stato */
            ho_postazione = 0;
            stazione_attuale = -1;
            sem_attuale = NULL;
            serviti = 0;
            pause_fatte = 0;
           
           
            /* ASPETTA INIZIO NUOVA GIORNATA */
            while (1) {
                sem_wait(sem_mutex);
                int fg = shm->fine_giornata;
                int ap = shm->assegnazioni_pronte;
                int attivo = shm->simulazione_attiva;
                sem_post(sem_mutex);
               
                if (!attivo) {
                    
                    goto fine_programma;  /* Terminazione */
                }
               
                if (!fg && ap) {
                    
                    break;  /* Nuova giornata pronta! */
                }
               
                usleep(100000);  /* 100ms */
            }
           
            continue;  /* Torna a inizio loop per leggere nuova assegnazione */
        }
       
        if (fine_giornata) {
            usleep(100000);
            continue;
        }
       
        /* ===== INIZIO GIORNATA: Leggi assegnazione e acquisici postazione ===== */
        if (!ho_postazione && assegnazioni_pronte) {
            /* Leggi assegnazione dalla shared memory */
            sem_wait(sem_mutex);
            stazione_attuale = shm->assegnazioni_operatori[mio_id];
            
            sem_post(sem_mutex);
           
            
            /* Scegli semaforo corretto in base alla stazione */
            sem_attuale = sem_stazioni[stazione_attuale];
           
            /* ACQUISISCE POSTAZIONE (BLOCCANTE se tutte occupate) */
            
            sem_wait(sem_attuale);
           
            
           
            /* Aggiorna contatori */
            sem_wait(sem_mutex);
            shm->operatori_attivi_stazione[stazione_attuale]++;
            shm->operatori_attivi_giornata++;
            sem_post(sem_mutex);
           
            ho_postazione = 1;
        }
       
        /* ===== LAVORA: Servi utenti ===== */
        if (ho_postazione) {
            /* Logica pause (invariata dal codice originale) */
            if (pause_fatte < cfg.nof_pause && serviti > 5 && (rand() % 100) < 10) {
                sem_wait(sem_mutex);
                if (shm->operatori_attivi_stazione[stazione_attuale] > 1) {
                    shm->operatori_attivi_stazione[stazione_attuale]--;
                    shm->pause_oggi++;
                    sem_post(sem_mutex);
                    sem_post(sem_attuale);
                    pause_fatte++;
                    int tempo_pausa = 5 + rand() % 10;
                    struct timespec ts = {0, tempo_pausa * cfg.n_nano_secs};
                    nanosleep(&ts, NULL);
                    sem_wait(sem_attuale);
                    sem_wait(sem_mutex);
                    shm->operatori_attivi_stazione[stazione_attuale]++;
                    sem_post(sem_mutex);
                } else {
                    sem_post(sem_mutex);
                }
            }
           
            /* Riceve richiesta dalla coda messaggi */
            Messaggio msg;
            ssize_t ret = msgrcv(msgid, &msg, sizeof(Messaggio) - sizeof(long),
                                 stazione_attuale + 1, IPC_NOWAIT);
           
            if (ret < 0) {
                if (errno == ENOMSG) {
                    usleep(50000);  /* 50ms - nessun messaggio in coda */
                    continue;
                }
                continue;
            }
           
            /* ===== SERVE UTENTE ===== */
            int disponibile = 0;
            int tipo_servito = msg.tipo_piatto;
           
            sem_wait(sem_mutex);
           
            if (stazione_attuale == STAZ_PRIMI) {
                /* Gestione primi */
                if (msg.tipo_piatto < MAX_TIPI_PRIMI &&
                    shm->porzioni_primi[msg.tipo_piatto] > 0) {
                    /* Piatto richiesto disponibile */
                    shm->porzioni_primi[msg.tipo_piatto]--;
                    disponibile = 1;
                
                    strncpy(msg.nome_piatto, shm->menu.primi[tipo_servito].nome, MAX_NOME - 1);
                    shm->piatti_distribuiti_oggi[stazione_attuale]++;
                }
               
            } else if (stazione_attuale == STAZ_SECONDI) {
                /* Gestione secondi */
                if (msg.tipo_piatto < MAX_TIPI_SECONDI &&
                    shm->porzioni_secondi[msg.tipo_piatto] > 0) {
                    /* Piatto richiesto disponibile */
                    shm->porzioni_secondi[msg.tipo_piatto]--;
                    disponibile = 1;
                
                    strncpy(msg.nome_piatto, shm->menu.secondi[tipo_servito].nome, MAX_NOME - 1);
                    shm->piatti_distribuiti_oggi[stazione_attuale]++;
                }
               
            } else if (stazione_attuale == STAZ_COFFEE) {
                /* Coffee sempre disponibile */
                disponibile = 1;
                if (msg.tipo_piatto >= MAX_TIPI_COFFEE) msg.tipo_piatto = 0;
                strncpy(msg.nome_piatto, shm->menu.coffee[msg.tipo_piatto].nome, MAX_NOME - 1);
                shm->piatti_distribuiti_oggi[stazione_attuale]++;
            }
           
            sem_post(sem_mutex);
           
            /* Aggiorna tipo piatto nella risposta */
            msg.tipo_piatto = tipo_servito;
           
            /* Simula tempo di servizio */
            int avg_tempo = (stazione_attuale == STAZ_PRIMI) ? cfg.avg_srvc_primi :
                            (stazione_attuale == STAZ_SECONDI) ? cfg.avg_srvc_main_course :
                            cfg.avg_srvc_coffee;
            int percentuale = (stazione_attuale == STAZ_COFFEE) ? 80 : 50;
            simula_servizio(avg_tempo, percentuale, cfg.n_nano_secs);
           
            /* Invia risposta */
            msg.mtype = msg.pid;
            msg.successo = disponibile;
           
            if (msgsnd(msgid, &msg, sizeof(Messaggio) - sizeof(long), 0) < 0) {
                perror("msgsnd risposta");
            }
           
            if (disponibile) {
                serviti++;
            } 
        }
    }
   
fine_programma:
    /* Cleanup finale */
    if (ho_postazione) {
        
        sem_post(sem_attuale);
        sem_wait(sem_mutex);
        shm->operatori_attivi_stazione[stazione_attuale]--;
        sem_post(sem_mutex);
    }
   
    chiudi_sem(sem_mutex);
    chiudi_sem(sem_init);
    chiudi_sem(sem_primi);
    chiudi_sem(sem_secondi);
    chiudi_sem(sem_coffee);
    chiudi_shm(shm);
   
    
   
    return 0;
}
