WITH active_namespaces AS (
    SELECT 
        -- Base namespace information
        n.dim_namespace_id,
        n.namespace_name,
        n.created_at,
        n.creator_id,
        users.user_name as creator_name,
        users.email as creator_email,
        SPLIT_PART(users.email, '@', 2) as domain,
        mc.DIM_CRM_ACCOUNT_ID,
        a.CRM_ACCOUNT_NAME,
        u.umau_28_days_user as monthly_active_users,

        -- Additional Time-Based Raw Metrics
        DATEDIFF('day', n.created_at, CURRENT_DATE) as namespace_age_days,

        -- 1. Core Development Workflow Metrics
        u.ci_builds_28_days_user,
        u.ci_pipelines_28_days_user,
        u.ci_pipeline_config_repository_28_days_user,
        u.commit_ci_config_file_28_days_user,
        u.source_code_pushes_all_time_event,
        u.web_ide_edit_28_days_user,

        -- 2. Collaboration Metrics
        u.code_review_user_approve_mr_28_days_user,
        u.protected_branches_28_days_user,
        u.merge_requests_with_required_code_owners_28_days_user,

        -- 3. Project Management Metrics
        u.project_management_issue_milestone_changed_28_days_user,
        u.project_management_issue_iteration_changed_28_days_user,
        u.issues_edit_28_days_user,
        u.service_desk_issues_28_days_user,

        -- 4. DevOps Practice Metrics
        u.auto_devops_pipelines_28_days_user,
        u.successful_deployments_28_days_user,
        u.failed_deployments_28_days_user,
        u.deployments_28_days_event,
        u.analytics_value_stream_28_days_event,
        u.ci_internal_pipelines_all_time_event,
        u.ci_external_pipelines_all_time_event,

        -- 5. Advanced Feature Usage
        u.packages_28_days_event,
        u.releases_28_days_user,
        u.feature_flags_all_time_event,
        u.analytics_28_days_user,

        -- 6. Security Practice Metrics
        u.user_sast_jobs_28_days_user,
        u.user_secret_detection_jobs_28_days_user,
        u.user_dependency_scanning_jobs_28_days_user,
        u.user_unique_users_all_secure_scanners_28_days_user,

        -- 7. Infrastructure Metrics
        u.project_clusters_enabled_28_days_user,
        u.active_project_runners_all_time_event,
        u.terraform_state_api_28_days_user,
        u.gitaly_servers_all_time_event

    FROM PROD.COMMON.dim_namespace n
    INNER JOIN PROD.COMMON_MART_PRODUCT.MART_PRODUCT_USAGE_FREE_USER_METRICS_MONTHLY u
        ON n.dim_namespace_id = u.dim_namespace_id
    LEFT JOIN PROD.legacy.gitlab_dotcom_users_xf users
        ON n.creator_id = users.user_id
    LEFT JOIN PROD.COMMON.dim_marketing_contact_no_pii mc
        ON users.user_id = mc.gitlab_dotcom_user_id
    LEFT JOIN PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CRM_ACCOUNT a
        ON mc.DIM_CRM_ACCOUNT_ID = a.DIM_CRM_ACCOUNT_ID
    LEFT JOIN RAW.snapshots.gitlab_dotcom_gitlab_subscriptions_snapshots subs
        ON n.dim_namespace_id = subs.namespace_id
        AND subs.DBT_VALID_TO IS NULL  -- Get current subscription record
    WHERE u.REPORTING_MONTH = DATE_TRUNC('MONTH', DATEADD(MONTH, -1, CURRENT_DATE))
        AND n.IS_SETUP_FOR_COMPANY = TRUE
        AND n.namespace_type = 'Group'
        AND u.delivery_type = 'SaaS'
        AND mc.DIM_CRM_ACCOUNT_ID IS NOT NULL
        AND u.umau_28_days_user > 0

        AND (subs.namespace_id IS NULL  -- No subscription record
             OR subs.end_date < CURRENT_DATE)  -- Expired subscription
        AND domain NOT IN ('gmail.com',
                            'hotmail.com',
                            'outlook.com',
                            'yahoo.com',
                            'qq.com',
                            'icloud.com',
                            'mail.ru',
                            'protonmail.com',
                            '163.com',
                            'yandex.ru',
                            'proton.me',
                            'rambler.ru',
                            'live.com',
                            'googlemail.com',
                            'yahoo.fr',
                            'me.com',
                            'hotmail.fr',
                            'gmx.de',
                            'naver.com',
                            'web.de',
                            'aol.com',
                            'outlook.fr',
                            'hotmail.co.uk',
                            'msn.com',
                            'yahoo.co.uk',
                            '126.com',
                            '126.com',
                            'yahoo.co.jp',
                            'bk.ru',
                            'comcast.net',
                            'mail.com',
                            'free.fr',
                            'live.fr',
                            'outlook.de',
                            'foxmail.com',
                            'ymail.com',
                            'gmx.net',
                            'ya.ru',
                            'orange.fr',
                            'mac.com',
                            'yandex.com',
                            'libero.it',
                            'yahoo.co.in',
                            'btinternet.com',
                            'wp.pl',
                            'laposte.net',
                            't-online.de',
                            'inbox.ru',
                            'seznam.cz',
                            'gmx.com',
                            'list.ru',
                            'ukr.net',
                            'hotmail.it',
                            'yahoo.com.br',
                            'outlook.co.id',
                            'yahoo.de',
                            'comcast.com',
                            'live.co.uk',
                            'hanmail.net',
                            'hotmail.de',
                            'gmx.at',
                            'sky.com',
                            'yahoo.es',
                            'verizon.net',
                            'outlook.es',
                            'fastmail.com',
                            'fastmail.com',
                            'yahoo.ca',
                            'live.nl',
                            'outlook.jp',
                            'telenet.be',
                            'rediffmail.com',
                            'hotmail.es',
                            'yahoo.it',
                            'outlook.it',
                            'rogers.com',
                            'rocketmail.com',
                            'cable.comcast.com',
                            'phantom-mail.io',
                            'wanadoo.fr',
                            'att.net',
                            'shaw.ca',
                            'bvrithyderabad.edu.in',
                            'live.de',
                            'email.com',
                            'yahoo.com.tw',
                            'yopmail.com',
                            'yopmail.com',
                            'outlook.com.br',
                            'abc.com',
                            'windowslive.com',
                            '139.com',
                            'sbcglobal.net',
                            'yahoo.com.sg',
                            'yahoo.in',
                            'cox.com',
                            'live.it',
                            'vip.qq.com',
                            'tiscali.it',
                            'yahoo.com.au',
                            'email.cz',
                            'op.pl',
                            'xs4all.nl',
                            'yeah.net',
                            'interia.pl',
                            'cox.net',
                            'yahoo.co.id',
                            'live.ca',
                            'live.cn',
                            'mail.de',
                            'sina.com',
                            'hotmail.co.jp',
                            'aliyun.com',
                            'ntlworld.com',
                            'ziggo.nl',
                            'live.in',
                            'live.se',
                            'freenet.de',
                            'live.com.au',
                            'skynet.be',
                            'ancestry.com',
                            'alice.it',
                            'live.dk',
                            'zoho.com',
                            'centrum.cz',
                            'yahoo.com.hk',
                            'hotmail.ca',
                            'outlook.com.au',
                            'bellsouth.net',
                            'onet.pl',
                            'tut.by',
                            'videotron.ca',
                            'yahoo.com.ar',
                            'nus.edu.sg',
                            'bigpond.com',
                            'blueyonder.co.uk',
                            'hotmail.com.br',
                            'live.com.mx',
                            'mail7.io',
                            'outlook.in',
                            'yahoo.com.mx',
                            'charter.net',
                            'telstra.com.au',
                            'yahoo.gr',
                            'earthlink.net',
                            'home.nl',
                            'outlook.pt',
                            'consultant.com',
                            'saudia.com',
                            'virginmedia.com',
                            'outlook.com.vn',
                            'sina.cn',
                            'test.com',
                            'test.com',
                            'usa.com',
                            'engineer.com',
                            'vp.pl',
                            'arcor.de',
                            'hotmail.nl',
                            'hotmail.ch',
                            'iinet.net.au',
                            'kpnmail.nl',
                            'live.be',
                            'live.ru',
                            'outlook.sg',
                            'buzblox.com',
                            'netscape.net',
                            'uol.com.br',
                            'outlook.be',
                            'outlook.com.tr',
                            'sapo.pt',
                            'em2lab.com',
                            'virgilio.it',
                            'funvane.com',
                            '189.cn',
                            'i.ua',
                            'runbox.com',
                            'xtra.co.nz',
                            'aon.at',
                            'bell.net',
                            'live.jp',
                            'live.no',
                            'onet.eu',
                            'optonline.net',
                            'optusnet.com.au',
                            'ro.ru',
                            'dxice.com',
                            'outlook.at',
                            'frontier.com',
                            'live.com.ar',
                            'mail.bg',
                            'yahoo.ro',
                            'outlook.dk',
                            'outlook.ie',
                            'internode.on.net',
                            'live.at',
                            'live.com.pt',
                            'telefonica.net',
                            'terra.com.br',
                            'yahoo.se',
                            'aim.com',
                            'poczta.fm',
                            'post.cz',
                            'programmer.net',
                            'planet.nl',
                            'upcmail.nl',
                            'prevcure.com',
                            'kolumbus.fi',
                            'mindspring.com',
                            'outlook.sa',
                            'poczta.onet.pl',
                            'nespressopixie.com',
                            'googlegroups.com',
                            'y7mail.com',
                            'yahoo.ie',
                            'bol.com.br',
                            'outlook.kr',
                            'live.com.sg',
                            'live.ie',
                            'twc.com',
                            'sdf.com',
                            '123.com',
                            'chacuo.net',
                            'name.com',
                            'null.net',
                            'oath.com',
                            'outlook.co.th',
                            'outlook.cz',
                            'quicknet.nl',
                            'singnet.com.sg',
                            'yahoo.co.nz',
                            'casema.nl',
                            'chello.nl',
                            'fastmail.fm',
                            'hetnet.nl',
                            'inwind.it',
                            'live.cl',
                            'nc.rr.com',
                            'netcourrier.com',
                            'pacbell.net',
                            'telstra.com',
                            'sharklasers.com',
                            'sharklasers.com',
                            'getnada.com',
                            'dr.com',
                            'gazeta.pl',
                            'hotmail.co.nz',
                            'live.co.za',
                            'rediff.com',
                            'usa.net',
                            'yahoo.com.ph',
                            'juno.com',
                            'my.com',
                            'post.com',
                            'sohu.com',
                            'talk21.com',
                            'hotmail.com.au',
                            'linuxmail.org',
                            'mail.ee',
                            'myself.com',
                            'outlook.my',
                            'thraml.com',
                            'yahoo.dk',
                            'mailinator.com',
                            'asdf.com',
                            'mailinator.com',
                            'address.com',
                            'bigpond.net.au',
                            'cs.com',
                            'fastmail.net',
                            'techie.com',
                            'tiscali.co.uk',
                            'yahoo.no',
                            'bluemail.ch',
                            'email.it',
                            'freemail.hu',
                            'korea.com',
                            'outlook.co.nz',
                            'outlook.hu',
                            'sent.com',
                            'spoko.pl',
                            'swbell.net',
                            'tpg.com.au',
                            'yahoo.com.vn',
                            'yahoo.pl',
                            'elisanet.fi',
                            'eml.cc',
                            'iname.com',
                            'outlook.cl',
                            'outlook.co.il',
                            'ozemail.com.au',
                            'q.com',
                            'tom.com',
                            'adam.com.au',
                            'caramail.com',
                            'earthcam.net',
                            'europe.com',
                            'gmx.li',
                            'hotmail.fi',
                            'hushmail.com',
                            'lenta.ru',
                            'msn.cn',
                            'naseej.com',
                            'netc.fr',
                            'outlook.ph',
                            'ptd.net',
                            'sudomail.com',
                            'telfort.nl',
                            'workmail.com',
                            'trash-mail.com',
                            'maildrop.cc',
                            'ameritech.net',
                            'btconnect.com',
                            'cyberservices.com',
                            'detik.com',
                            'eircom.net',
                            'facebook.com',
                            'mchsi.com',
                            'netzero.net',
                            'ua.fm',
                            'unitybox.de',
                            'virgin.net',
                            'worldnet.att.net',
                            'yahoo.co.kr',
                            'bigmir.net',
                            'eurosport.com',
                            'inbox.com',
                            'mm.st',
                            'mydomain.com',
                            'netspace.net.au',
                            'online.nl',
                            'quantentunnel.de',
                            'rcn.com',
                            'roadrunner.com',
                            'snkmail.com',
                            'tech-center.com',
                            'technologist.com',
                            'tx.rr.com')
)

SELECT 
    -- Original fields from the CTE
    *,
    
    -- Core Development Score Components (40 pts max)
    CASE WHEN ci_pipelines_28_days_user > 0 THEN 10 ELSE 0 END as ci_pipeline_score,
    CASE 
        WHEN ci_builds_28_days_user > 10 THEN 10
        WHEN ci_builds_28_days_user > 0 THEN 5
        ELSE 0 
    END as ci_builds_score,
    CASE 
        WHEN deployments_28_days_event > 50 THEN 20
        WHEN deployments_28_days_event > 10 THEN 15
        WHEN deployments_28_days_event > 0 THEN 10
        ELSE 0 
    END as deployment_score,
    
    -- Collaboration Score Components (30 pts max)
    CASE WHEN code_review_user_approve_mr_28_days_user > 0 THEN 10 ELSE 0 END as code_review_score,
    CASE WHEN protected_branches_28_days_user > 0 THEN 10 ELSE 0 END as protected_branches_score,
    CASE WHEN issues_edit_28_days_user > 0 THEN 10 ELSE 0 END as issue_tracking_score,
    
    -- Advanced Features Score Components (30 pts max)
    CASE WHEN user_unique_users_all_secure_scanners_28_days_user > 0 THEN 10 ELSE 0 END as security_score,
    CASE WHEN analytics_28_days_user > 0 THEN 10 ELSE 0 END as analytics_score,
    CASE WHEN feature_flags_all_time_event > 0 THEN 10 ELSE 0 END as feature_flags_score,
    
    -- Category Subtotals
    LEAST(40, 
        CASE WHEN ci_pipelines_28_days_user > 0 THEN 10 ELSE 0 END +
        CASE WHEN ci_builds_28_days_user > 10 THEN 10
             WHEN ci_builds_28_days_user > 0 THEN 5
             ELSE 0 END +
        CASE WHEN deployments_28_days_event > 50 THEN 20
             WHEN deployments_28_days_event > 10 THEN 15
             WHEN deployments_28_days_event > 0 THEN 10
             ELSE 0 END
    ) as core_development_score,
    
    LEAST(30,
        CASE WHEN code_review_user_approve_mr_28_days_user > 0 THEN 10 ELSE 0 END +
        CASE WHEN protected_branches_28_days_user > 0 THEN 10 ELSE 0 END +
        CASE WHEN issues_edit_28_days_user > 0 THEN 10 ELSE 0 END
    ) as collaboration_score,
    
    LEAST(30,
        CASE WHEN user_unique_users_all_secure_scanners_28_days_user > 0 THEN 10 ELSE 0 END +
        CASE WHEN analytics_28_days_user > 0 THEN 10 ELSE 0 END +
        CASE WHEN feature_flags_all_time_event > 0 THEN 10 ELSE 0 END
    ) as advanced_features_score,
    
    -- Total Activity Score
    LEAST(40, 
        CASE WHEN ci_pipelines_28_days_user > 0 THEN 10 ELSE 0 END +
        CASE WHEN ci_builds_28_days_user > 10 THEN 10
             WHEN ci_builds_28_days_user > 0 THEN 5
             ELSE 0 END +
        CASE WHEN deployments_28_days_event > 50 THEN 20
             WHEN deployments_28_days_event > 10 THEN 15
             WHEN deployments_28_days_event > 0 THEN 10
             ELSE 0 END
    ) +
    LEAST(30,
        CASE WHEN code_review_user_approve_mr_28_days_user > 0 THEN 10 ELSE 0 END +
        CASE WHEN protected_branches_28_days_user > 0 THEN 10 ELSE 0 END +
        CASE WHEN issues_edit_28_days_user > 0 THEN 10 ELSE 0 END
    ) +
    LEAST(30,
        CASE WHEN user_unique_users_all_secure_scanners_28_days_user > 0 THEN 10 ELSE 0 END +
        CASE WHEN analytics_28_days_user > 0 THEN 10 ELSE 0 END +
        CASE WHEN feature_flags_all_time_event > 0 THEN 10 ELSE 0 END
    ) as total_activity_score,
    
    -- Activity Level
    CASE 
        WHEN (LEAST(40, 
            CASE WHEN ci_pipelines_28_days_user > 0 THEN 10 ELSE 0 END +
            CASE WHEN ci_builds_28_days_user > 10 THEN 10
                 WHEN ci_builds_28_days_user > 0 THEN 5
                 ELSE 0 END +
            CASE WHEN deployments_28_days_event > 50 THEN 20
                 WHEN deployments_28_days_event > 10 THEN 15
                 WHEN deployments_28_days_event > 0 THEN 10
                 ELSE 0 END
        ) +
        LEAST(30,
            CASE WHEN code_review_user_approve_mr_28_days_user > 0 THEN 10 ELSE 0 END +
            CASE WHEN protected_branches_28_days_user > 0 THEN 10 ELSE 0 END +
            CASE WHEN issues_edit_28_days_user > 0 THEN 10 ELSE 0 END
        ) +
        LEAST(30,
            CASE WHEN user_unique_users_all_secure_scanners_28_days_user > 0 THEN 10 ELSE 0 END +
            CASE WHEN analytics_28_days_user > 0 THEN 10 ELSE 0 END +
            CASE WHEN feature_flags_all_time_event > 0 THEN 10 ELSE 0 END
        )) >= 40 THEN 'High Activity'
        WHEN (LEAST(40, 
            CASE WHEN ci_pipelines_28_days_user > 0 THEN 10 ELSE 0 END +
            CASE WHEN ci_builds_28_days_user > 10 THEN 10
                 WHEN ci_builds_28_days_user > 0 THEN 5
                 ELSE 0 END +
            CASE WHEN deployments_28_days_event > 50 THEN 20
                 WHEN deployments_28_days_event > 10 THEN 15
                 WHEN deployments_28_days_event > 0 THEN 10
                 ELSE 0 END
        ) +
        LEAST(30,
            CASE WHEN code_review_user_approve_mr_28_days_user > 0 THEN 10 ELSE 0 END +
            CASE WHEN protected_branches_28_days_user > 0 THEN 10 ELSE 0 END +
            CASE WHEN issues_edit_28_days_user > 0 THEN 10 ELSE 0 END
        ) +
        LEAST(30,
            CASE WHEN user_unique_users_all_secure_scanners_28_days_user > 0 THEN 10 ELSE 0 END +
            CASE WHEN analytics_28_days_user > 0 THEN 10 ELSE 0 END +
            CASE WHEN feature_flags_all_time_event > 0 THEN 10 ELSE 0 END
        )) >= 15 THEN 'Medium Activity'
        ELSE 'Low Activity'
    END as activity_level,

    COALESCE(
        -- Core Development Usage
        CASE 
            WHEN core_development_score >= 30 
                THEN 'This namespace demonstrates intensive development activity with extensive CI/CD usage and deployment practices. '
            WHEN core_development_score >= 15 
                THEN 'This namespace shows moderate development activity with regular CI/CD pipeline usage. '
            WHEN core_development_score > 0 
                THEN 'This namespace has basic development activity with minimal CI/CD usage. '
            ELSE ''
        END ||
        
        -- Deployment Volume
        CASE 
            WHEN deployments_28_days_event > 50 
                THEN 'They are running a high-volume deployment environment with over 50 deployments per month, indicating mature DevOps practices. '
            WHEN deployments_28_days_event > 10 
                THEN 'They maintain regular deployment activity with 10-50 deployments monthly, showing growing DevOps maturity. '
            WHEN deployments_28_days_event > 0 
                THEN 'They have started implementing deployment practices with occasional deployments. '
            ELSE ''
        END ||
        
        -- Collaboration Patterns
        CASE 
            WHEN collaboration_score >= 20 
                THEN 'The team shows strong collaboration practices, actively using code reviews, protected branches, and issue tracking. '
            WHEN collaboration_score >= 10 
                THEN 'There is moderate team collaboration with some usage of GitLab''s collaboration features. '
            WHEN collaboration_score > 0 
                THEN 'The team is beginning to adopt collaboration features. '
            ELSE ''
        END ||
        
        -- User Activity Scale
        CASE 
            WHEN monthly_active_users > 10 
                THEN 'This is a sizeable team with over 10 active users engaging with the platform monthly. '
            WHEN monthly_active_users > 5 
                THEN 'This is a medium-sized team with 5-10 active users. '
            ELSE 'This is a small team with less than 5 active users. '
        END ||
        
        -- Advanced Features - Security
        CASE 
            WHEN user_sast_jobs_28_days_user > 0 
                THEN 'The team has implemented SAST scanning for code security. '
            ELSE ''
        END ||
        
        CASE 
            WHEN user_secret_detection_jobs_28_days_user > 0 
                THEN 'They are actively using secret detection to prevent credential exposure. '
            ELSE ''
        END ||
        
        CASE 
            WHEN user_dependency_scanning_jobs_28_days_user > 0 
                THEN 'Dependency scanning is in place to monitor third-party vulnerabilities. '
            ELSE ''
        END ||
        
        -- Advanced Features - Analytics & Planning
        CASE 
            WHEN analytics_28_days_user > 0 
                THEN 'The team utilizes GitLab analytics for project insights. '
            ELSE ''
        END ||
        
        CASE 
            WHEN analytics_value_stream_28_days_event > 0 
                THEN 'They are leveraging value stream analytics to optimize their development workflow. '
            ELSE ''
        END ||
        
        -- Advanced Features - Infrastructure
        CASE 
            WHEN project_clusters_enabled_28_days_user > 0 
                THEN 'They have configured Kubernetes clusters for deployment infrastructure. '
            ELSE ''
        END ||
        
        CASE 
            WHEN terraform_state_api_28_days_user > 0 
                THEN 'The team is managing infrastructure as code using Terraform integration. '
            ELSE ''
        END ||
        
        -- Advanced Features - Release Management
        CASE 
            WHEN feature_flags_all_time_event > 0 
                THEN 'Feature flags are being used for controlled feature rollouts. '
            ELSE ''
        END ||
        
        CASE 
            WHEN packages_28_days_event > 0 
                THEN 'They are utilizing GitLab package registry for artifact management. '
            ELSE ''
        END ||
        
        CASE 
            WHEN releases_28_days_user > 0 
                THEN 'The team is managing releases through GitLab''s release features. '
            ELSE ''
        END ||
        
        -- Activity Level Summary
        CASE 
            WHEN activity_level = 'High Activity' 
                THEN 'Overall, this is a highly active namespace that would benefit from additional Enterprise features and support.'
            WHEN activity_level = 'Medium Activity' 
                THEN 'Overall, this namespace shows promising activity levels and could benefit from additional GitLab features.'
            ELSE 'Overall, this namespace has opportunity for increased GitLab adoption and usage.'
        END,
        'Limited usage data available for this namespace.'
    ) as "Usage Summary"

FROM active_namespaces
ORDER BY total_activity_score DESC;