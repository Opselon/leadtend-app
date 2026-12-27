// Real public API data captured from https://leadtend.tech on 2026-12-27
// for golden screenshots. Values are verbatim (display fields only);
// the live catalog had 79 services at capture time.
// Screenshots must never show invented data — refresh this capture
// instead of editing values by hand.
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';

const realCatalogTotal = 79;

final realServices = <ServiceOffering>[
  const ServiceOffering(
    JsonRecord({
      'service_code': 'website-design-development',
      'service_name': 'Website Design & Development',
      'service_group': 'presence',
      'tagline':
          'A fast, credible website built to turn visits into enquiries.',
      'price_label': 'From \$590',
      'billing_period': 'one_time',
      'effective_price_usd': 590,
      'base_price_usd': 590,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'website-upgrade-seo-audit',
      'service_name': 'Website Upgrade & SEO Audit',
      'service_group': 'presence',
      'tagline':
          'Find out exactly what is holding your current site back — then fix it in priority order.',
      'price_label': 'From \$290',
      'billing_period': 'one_time',
      'effective_price_usd': 290,
      'base_price_usd': 290,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'local-seo-google-maps',
      'service_name': 'Local SEO & Google Maps Optimization',
      'service_group': 'presence',
      'tagline':
          'Show up where nearby customers actually search: maps and local results.',
      'price_label': 'From \$249/month',
      'billing_period': 'monthly',
      'effective_price_usd': 249,
      'base_price_usd': 249,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'online-booking-reservation-systems',
      'service_name': 'Online Booking & Reservation Systems',
      'service_group': 'operations',
      'tagline':
          'Let customers book appointments, tables, rooms or services online — without phone tag.',
      'price_label': 'From \$890',
      'billing_period': 'one_time',
      'effective_price_usd': 890,
      'base_price_usd': 890,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'crm-lead-management',
      'service_name': 'CRM & Lead Management',
      'service_group': 'operations',
      'tagline':
          'One pipeline for every lead: discovered, contacted, followed up, won.',
      'price_label': 'From \$1290',
      'billing_period': 'one_time',
      'effective_price_usd': 1290,
      'base_price_usd': 1290,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'ai-automation-agents-chatbots',
      'service_name': 'AI Automation, Agents & Chatbots',
      'service_group': 'automation',
      'tagline':
          'Practical AI for follow-up, qualification and routine questions — with human oversight.',
      'price_label': 'From \$1490',
      'billing_period': 'one_time',
      'effective_price_usd': 1490,
      'base_price_usd': 1490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'whatsapp-instagram-business-setup',
      'service_name': 'WhatsApp & Instagram Business Setup',
      'service_group': 'automation',
      'tagline':
          'Business messaging set up properly: profiles, catalogues and opt-in workflows.',
      'price_label': 'From \$390',
      'billing_period': 'one_time',
      'effective_price_usd': 390,
      'base_price_usd': 390,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'e-commerce',
      'service_name': 'E-Commerce',
      'service_group': 'presence',
      'tagline':
          'An online store structured around how your customers actually buy.',
      'price_label': 'From \$1490',
      'billing_period': 'one_time',
      'effective_price_usd': 1490,
      'base_price_usd': 1490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'web-applications',
      'service_name': 'Web Applications',
      'service_group': 'operations',
      'tagline':
          'Custom web software scoped to the smallest version that solves the real problem.',
      'price_label': 'From \$2490',
      'billing_period': 'one_time',
      'effective_price_usd': 2490,
      'base_price_usd': 2490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'mobile-apps',
      'service_name': 'Mobile Apps',
      'service_group': 'operations',
      'tagline': 'A mobile app only when an app is genuinely the right tool.',
      'price_label': 'From \$3490',
      'billing_period': 'one_time',
      'effective_price_usd': 3490,
      'base_price_usd': 3490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'custom-business-systems-dashboards',
      'service_name': 'Custom Business Systems & Dashboards',
      'service_group': 'operations',
      'tagline':
          'Role-based dashboards and internal systems with precisely defined metrics.',
      'price_label': 'From \$2990',
      'billing_period': 'one_time',
      'effective_price_usd': 2990,
      'base_price_usd': 2990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'api-integrations',
      'service_name': 'API Integrations',
      'service_group': 'operations',
      'tagline':
          'Systems connected with retries, idempotency and end-to-end verification.',
      'price_label': 'From \$790',
      'billing_period': 'one_time',
      'effective_price_usd': 790,
      'base_price_usd': 790,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'maintenance-support',
      'service_name': 'Maintenance & Support',
      'service_group': 'automation',
      'tagline':
          'Updates, backups and monitoring on schedule, with changes logged.',
      'price_label': 'From \$99/month',
      'billing_period': 'monthly',
      'effective_price_usd': 99,
      'base_price_usd': 99,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'technical-seo',
      'service_name': 'Technical SEO',
      'service_group': 'growth',
      'tagline':
          'Fix the technical foundations search engines use to crawl, index and rank your site.',
      'price_label': 'From \$490',
      'billing_period': 'one_time',
      'effective_price_usd': 490,
      'base_price_usd': 490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'content-marketing-seo',
      'service_name': 'Content Marketing & SEO Copywriting',
      'service_group': 'growth',
      'tagline':
          'Service and location content that answers real customer questions and earns search visibility.',
      'price_label': 'From \$399/month',
      'billing_period': 'monthly',
      'effective_price_usd': 399,
      'base_price_usd': 399,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'paid-ads-setup',
      'service_name': 'Paid Ads Setup (Google & Meta)',
      'service_group': 'growth',
      'tagline':
          'Campaigns set up with clean tracking, honest landing pages and budgets you control.',
      'price_label': 'From \$490',
      'billing_period': 'one_time',
      'effective_price_usd': 490,
      'base_price_usd': 490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'social-media-management',
      'service_name': 'Social Media Management',
      'service_group': 'growth',
      'tagline':
          'A consistent, credible social presence run on a calendar you approve.',
      'price_label': 'From \$399/month',
      'billing_period': 'monthly',
      'effective_price_usd': 399,
      'base_price_usd': 399,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'brand-identity-design',
      'service_name': 'Brand Identity Design',
      'service_group': 'growth',
      'tagline':
          'A logo and visual identity that makes your business look as good as it is.',
      'price_label': 'From \$690',
      'billing_period': 'one_time',
      'effective_price_usd': 690,
      'base_price_usd': 690,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'ui-ux-design',
      'service_name': 'UI/UX Design',
      'service_group': 'growth',
      'tagline':
          'Interfaces designed around how your customers and team actually work.',
      'price_label': 'From \$890',
      'billing_period': 'one_time',
      'effective_price_usd': 890,
      'base_price_usd': 890,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'landing-pages-campaigns',
      'service_name': 'Landing Pages & Campaign Pages',
      'service_group': 'growth',
      'tagline':
          'Focused pages for one offer, one audience, one action — measured end to end.',
      'price_label': 'From \$390',
      'billing_period': 'one_time',
      'effective_price_usd': 390,
      'base_price_usd': 390,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'email-marketing-automation',
      'service_name': 'Email Marketing & Automation',
      'service_group': 'growth',
      'tagline':
          'Opt-in email that brings customers back — welcome, reminder and win-back flows.',
      'price_label': 'From \$590',
      'billing_period': 'one_time',
      'effective_price_usd': 590,
      'base_price_usd': 590,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'review-reputation-management',
      'service_name': 'Review & Reputation Management',
      'service_group': 'growth',
      'tagline':
          'More honest reviews, answered well, on the platforms customers check.',
      'price_label': 'From \$149/month',
      'billing_period': 'monthly',
      'effective_price_usd': 149,
      'base_price_usd': 149,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'client-portals',
      'service_name': 'Client & Customer Portals',
      'service_group': 'operations',
      'tagline':
          'A secure place where your customers see bookings, documents, invoices and progress.',
      'price_label': 'From \$1490',
      'billing_period': 'one_time',
      'effective_price_usd': 1490,
      'base_price_usd': 1490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'inventory-management-systems',
      'service_name': 'Inventory & Stock Management',
      'service_group': 'operations',
      'tagline':
          'Know what you have, where it is, and when to reorder — without spreadsheet archaeology.',
      'price_label': 'From \$1490',
      'billing_period': 'one_time',
      'effective_price_usd': 1490,
      'base_price_usd': 1490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'pos-integration',
      'service_name': 'POS & Point-of-Sale Integration',
      'service_group': 'operations',
      'tagline':
          'Your till, store, stock and accounting finally agreeing with each other.',
      'price_label': 'From \$890',
      'billing_period': 'one_time',
      'effective_price_usd': 890,
      'base_price_usd': 890,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'erp-lite-business-management',
      'service_name': 'ERP-Lite Business Management Systems',
      'service_group': 'operations',
      'tagline':
          'Orders, stock, customers, tasks and finance views in one system sized for an SMB.',
      'price_label': 'From \$2990',
      'billing_period': 'one_time',
      'effective_price_usd': 2990,
      'base_price_usd': 2990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'hr-team-management-systems',
      'service_name': 'HR & Team Management Systems',
      'service_group': 'operations',
      'tagline':
          'Shifts, leave, documents and onboarding organised in one place your team uses.',
      'price_label': 'From \$1490',
      'billing_period': 'one_time',
      'effective_price_usd': 1490,
      'base_price_usd': 1490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'accounting-invoicing-integration',
      'service_name': 'Accounting & Invoicing Integration',
      'service_group': 'operations',
      'tagline':
          'Invoices, payments and records flowing into your accounting without re-typing.',
      'price_label': 'From \$890',
      'billing_period': 'one_time',
      'effective_price_usd': 890,
      'base_price_usd': 890,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'field-service-management',
      'service_name': 'Field Service & Job Management',
      'service_group': 'operations',
      'tagline':
          'Jobs, technicians, schedules and customer updates managed from one board.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'loyalty-membership-programs',
      'service_name': 'Loyalty & Membership Programs',
      'service_group': 'operations',
      'tagline':
          'Repeat customers recognised and rewarded — points, tiers or memberships that fit your margins.',
      'price_label': 'From \$890',
      'billing_period': 'one_time',
      'effective_price_usd': 890,
      'base_price_usd': 890,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'multi-location-management',
      'service_name': 'Multi-Location Management',
      'service_group': 'operations',
      'tagline':
          'Every branch consistent, visible and manageable from one place.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'ai-data-analysis',
      'service_name': 'AI Data Analysis & Insights',
      'service_group': 'automation',
      'tagline':
          'Your business data analysed with AI assistance — findings cited, estimates labelled.',
      'price_label': 'From \$990',
      'billing_period': 'one_time',
      'effective_price_usd': 990,
      'base_price_usd': 990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'crm-analyzer-ai',
      'service_name': 'CRM Analyzer (AI)',
      'service_group': 'automation',
      'tagline':
          'An AI layer over your existing CRM: pipeline health, stalled deals, next actions.',
      'price_label': 'From \$790',
      'billing_period': 'one_time',
      'effective_price_usd': 790,
      'base_price_usd': 790,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'ai-lead-qualification',
      'service_name': 'AI Lead Qualification & Sales Assistant',
      'service_group': 'automation',
      'tagline':
          'Enquiries qualified, summarised and drafted for your team — humans approve every send.',
      'price_label': 'From \$990',
      'billing_period': 'one_time',
      'effective_price_usd': 990,
      'base_price_usd': 990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'workflow-automation',
      'service_name': 'Workflow & Process Automation',
      'service_group': 'automation',
      'tagline':
          'The repetitive hand-offs between your tools, automated with visibility when they fail.',
      'price_label': 'From \$790',
      'billing_period': 'one_time',
      'effective_price_usd': 790,
      'base_price_usd': 790,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'document-automation',
      'service_name': 'Document & Proposal Automation',
      'service_group': 'automation',
      'tagline':
          'Quotes, proposals, contracts and reports generated from your real data in minutes.',
      'price_label': 'From \$690',
      'billing_period': 'one_time',
      'effective_price_usd': 690,
      'base_price_usd': 690,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'cloud-vps-hosting-setup',
      'service_name': 'Cloud & VPS Hosting Setup',
      'service_group': 'technology',
      'tagline':
          'Servers set up properly: secured, monitored, backed up, and documented.',
      'price_label': 'From \$390',
      'billing_period': 'one_time',
      'effective_price_usd': 390,
      'base_price_usd': 390,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'docker-cicd-devops',
      'service_name': 'Docker, CI/CD & DevOps',
      'service_group': 'technology',
      'tagline':
          'Reproducible builds, automated tests and deployments you can roll back.',
      'price_label': 'From \$790',
      'billing_period': 'one_time',
      'effective_price_usd': 790,
      'base_price_usd': 790,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'backup-disaster-recovery',
      'service_name': 'Backup & Disaster Recovery',
      'service_group': 'technology',
      'tagline':
          'Backups that are tested by restoring them — before you need them.',
      'price_label': 'From \$590',
      'billing_period': 'one_time',
      'effective_price_usd': 590,
      'base_price_usd': 590,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'security-hardening-audit',
      'service_name': 'Security Hardening & Audit',
      'service_group': 'technology',
      'tagline':
          'Practical security review and hardening for your website, server and accounts.',
      'price_label': 'From \$790',
      'billing_period': 'one_time',
      'effective_price_usd': 790,
      'base_price_usd': 790,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'monitoring-observability',
      'service_name': 'Monitoring & Observability',
      'service_group': 'technology',
      'tagline':
          'Know your site or system is down from us — not from a customer.',
      'price_label': 'From \$590',
      'billing_period': 'one_time',
      'effective_price_usd': 590,
      'base_price_usd': 590,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'business-intelligence-reporting',
      'service_name': 'Business Intelligence & Reporting',
      'service_group': 'technology',
      'tagline':
          'Reports management trusts: defined metrics, refreshed automatically, traceable to source.',
      'price_label': 'From \$1290',
      'billing_period': 'one_time',
      'effective_price_usd': 1290,
      'base_price_usd': 1290,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'react-native-flutter-apps',
      'service_name': 'Cross-Platform Apps (React Native & Flutter)',
      'service_group': 'operations',
      'tagline':
          'One codebase for iOS and Android, connected to your existing systems.',
      'price_label': 'From \$3490',
      'billing_period': 'one_time',
      'effective_price_usd': 3490,
      'base_price_usd': 3490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'e-learning-platforms',
      'service_name': 'E-Learning & Course Platforms',
      'service_group': 'operations',
      'tagline':
          'Courses, enrolment, payments and progress tracking under your own brand.',
      'price_label': 'From \$2990',
      'billing_period': 'one_time',
      'effective_price_usd': 2990,
      'base_price_usd': 2990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'marketplace-platforms',
      'service_name': 'Marketplace & Directory Platforms',
      'service_group': 'operations',
      'tagline':
          'Two-sided platforms: listings, search, enquiries or transactions, and moderation tools.',
      'price_label': 'From \$4990',
      'billing_period': 'one_time',
      'effective_price_usd': 4990,
      'base_price_usd': 4990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'technology-consulting',
      'service_name': 'Technology Consulting & Roadmapping',
      'service_group': 'technology',
      'tagline':
          'Independent technical advice before you spend: audits, vendor choices, build-vs-buy.',
      'price_label': 'From \$90/hour',
      'billing_period': 'hourly',
      'effective_price_usd': 90,
      'base_price_usd': 90,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'hotel-booking-engine-channel-manager',
      'service_name': 'Hotel Booking Engine & Channel Manager',
      'service_group': 'operations',
      'tagline':
          'Sell rooms direct and keep every channel\'s availability in sync.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'restaurant-ordering-qr-menu-systems',
      'service_name': 'Restaurant Ordering & QR Menu Systems',
      'service_group': 'operations',
      'tagline':
          'QR menus, table ordering and takeaway orders that land straight in your kitchen workflow.',
      'price_label': 'From \$1290',
      'billing_period': 'one_time',
      'effective_price_usd': 1290,
      'base_price_usd': 1290,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'clinic-dental-patient-management',
      'service_name': 'Clinic & Dental Patient Management Systems',
      'service_group': 'operations',
      'tagline':
          'Appointments, recalls and patient administration organised — clinical decisions stay with your clinicians.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'real-estate-listing-crm-systems',
      'service_name': 'Real Estate Listing & Agent CRM Systems',
      'service_group': 'operations',
      'tagline':
          'Listings, viewings and buyer follow-up in one system your agents actually update.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'automotive-service-dealer-systems',
      'service_name': 'Automotive Service & Dealer Systems',
      'service_group': 'operations',
      'tagline':
          'Service bookings, vehicle history and stock listings for workshops and dealers.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'fitness-gym-management-systems',
      'service_name': 'Fitness & Gym Management Systems',
      'service_group': 'operations',
      'tagline':
          'Memberships, class bookings and trainer schedules without the front-desk spreadsheet.',
      'price_label': 'From \$1490',
      'billing_period': 'one_time',
      'effective_price_usd': 1490,
      'base_price_usd': 1490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'legal-practice-management-systems',
      'service_name': 'Legal Practice Management Systems',
      'service_group': 'operations',
      'tagline':
          'Matters, deadlines and client documents organised — legal advice stays with your lawyers.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'education-school-management-systems',
      'service_name': 'School & Training Centre Management Systems',
      'service_group': 'operations',
      'tagline':
          'Admissions, timetables, attendance and parent communication in one place.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'logistics-fleet-delivery-tracking',
      'service_name': 'Logistics, Fleet & Delivery Tracking Systems',
      'service_group': 'operations',
      'tagline':
          'Dispatch, driver updates and proof of delivery your customers can see.',
      'price_label': 'From \$2490',
      'billing_period': 'one_time',
      'effective_price_usd': 2490,
      'base_price_usd': 2490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'property-management-rental-systems',
      'service_name': 'Property Management & Rental Systems',
      'service_group': 'operations',
      'tagline':
          'Tenants, rent status and maintenance requests managed without inbox archaeology.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'payment-gateway-integration',
      'service_name': 'Payment Gateway & Online Payments Integration',
      'service_group': 'technology',
      'tagline':
          'Card and local payment methods integrated properly — in your accounts, under your control.',
      'price_label': 'From \$690',
      'billing_period': 'one_time',
      'effective_price_usd': 690,
      'base_price_usd': 690,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'subscription-billing-systems',
      'service_name': 'Subscription & Recurring Billing Systems',
      'service_group': 'operations',
      'tagline':
          'Plans, renewals and failed-payment recovery for businesses that bill monthly.',
      'price_label': 'From \$1290',
      'billing_period': 'one_time',
      'effective_price_usd': 1290,
      'base_price_usd': 1290,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'retail-omnichannel-commerce',
      'service_name': 'Omnichannel Retail Systems',
      'service_group': 'operations',
      'tagline':
          'Store, web shop and messaging orders sharing one stock and one customer record.',
      'price_label': 'From \$2490',
      'billing_period': 'one_time',
      'effective_price_usd': 2490,
      'base_price_usd': 2490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'wholesale-b2b-ordering-portals',
      'service_name': 'Wholesale & B2B Ordering Portals',
      'service_group': 'operations',
      'tagline':
          'Trade customers order from your catalogue at their prices — no phone tag, no misread emails.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'event-ticketing-registration-systems',
      'service_name': 'Event Ticketing & Registration Systems',
      'service_group': 'operations',
      'tagline':
          'Sell tickets and register attendees with check-in that works at the door.',
      'price_label': 'From \$1490',
      'billing_period': 'one_time',
      'effective_price_usd': 1490,
      'base_price_usd': 1490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'warehouse-management-systems',
      'service_name': 'Warehouse Management Systems (WMS)',
      'service_group': 'operations',
      'tagline':
          'Barcode-driven receiving, picking and packing that keeps stock honest.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'recruitment-careers-platforms',
      'service_name': 'Recruitment & Careers Platforms',
      'service_group': 'operations',
      'tagline':
          'A careers page and applicant pipeline that respects candidates and your time.',
      'price_label': 'From \$1990',
      'billing_period': 'one_time',
      'effective_price_usd': 1990,
      'base_price_usd': 1990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'short-form-video-content-production',
      'service_name': 'Short-Form Video & Content Production',
      'service_group': 'growth',
      'tagline':
          'Reels, shorts and product videos planned, scripted and edited around your real offer.',
      'price_label': 'From \$490/month',
      'billing_period': 'monthly',
      'effective_price_usd': 490,
      'base_price_usd': 490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'conversion-rate-optimization',
      'service_name': 'Conversion Rate Optimization (CRO)',
      'service_group': 'growth',
      'tagline':
          'More enquiries from the traffic you already have — tested, not guessed.',
      'price_label': 'From \$690',
      'billing_period': 'one_time',
      'effective_price_usd': 690,
      'base_price_usd': 690,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'analytics-tracking-implementation',
      'service_name': 'Analytics & Tracking Implementation',
      'service_group': 'growth',
      'tagline':
          'Know which channel produced which enquiry — tracking you can trust.',
      'price_label': 'From \$390',
      'billing_period': 'one_time',
      'effective_price_usd': 390,
      'base_price_usd': 390,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'affiliate-partner-programs',
      'service_name': 'Affiliate & Partner Programs',
      'service_group': 'growth',
      'tagline':
          'Partners who send you customers, tracked and rewarded fairly.',
      'price_label': 'From \$890',
      'billing_period': 'one_time',
      'effective_price_usd': 890,
      'base_price_usd': 890,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'translation-localization-services',
      'service_name': 'Translation & Website Localization',
      'service_group': 'growth',
      'tagline':
          'Your website and materials in your customers\' languages — including right-to-left done properly.',
      'price_label': 'From \$390',
      'billing_period': 'one_time',
      'effective_price_usd': 390,
      'base_price_usd': 390,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'virtual-tours-360-showrooms',
      'service_name': 'Virtual Tours & 360° Showrooms',
      'service_group': 'growth',
      'tagline':
          'Let customers walk your space from their phone before they visit or book.',
      'price_label': 'From \$590',
      'billing_period': 'one_time',
      'effective_price_usd': 590,
      'base_price_usd': 590,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'voice-ai-phone-assistants',
      'service_name': 'Voice AI Phone Assistants',
      'service_group': 'automation',
      'tagline':
          'Missed calls answered, qualified and summarised — with human handover when it matters.',
      'price_label': 'From \$1490',
      'billing_period': 'one_time',
      'effective_price_usd': 1490,
      'base_price_usd': 1490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'telegram-bot-business-automation',
      'service_name': 'Telegram Bots & Mini Apps',
      'service_group': 'automation',
      'tagline':
          'Sales, booking and support inside Telegram, connected to your systems.',
      'price_label': 'From \$690',
      'billing_period': 'one_time',
      'effective_price_usd': 690,
      'base_price_usd': 690,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'sms-notification-systems',
      'service_name': 'SMS & Transactional Notification Systems',
      'service_group': 'automation',
      'tagline':
          'Confirmations, reminders and alerts that reach customers even without apps or email.',
      'price_label': 'From \$590',
      'billing_period': 'one_time',
      'effective_price_usd': 590,
      'base_price_usd': 590,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'ai-knowledge-base-internal-assistants',
      'service_name': 'AI Knowledge Base & Internal Assistants',
      'service_group': 'automation',
      'tagline':
          'Your team\'s documents answering questions — cited, access-controlled, honest about unknowns.',
      'price_label': 'From \$1290',
      'billing_period': 'one_time',
      'effective_price_usd': 1290,
      'base_price_usd': 1290,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'accessibility-audit-remediation',
      'service_name': 'Accessibility Audit & Remediation',
      'service_group': 'technology',
      'tagline':
          'Websites everyone can use — audited against WCAG, fixed in priority order.',
      'price_label': 'From \$590',
      'billing_period': 'one_time',
      'effective_price_usd': 590,
      'base_price_usd': 590,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'website-performance-optimization',
      'service_name': 'Website Performance Optimization',
      'service_group': 'technology',
      'tagline':
          'Faster pages, better Core Web Vitals, fewer visitors lost to waiting.',
      'price_label': 'From \$490',
      'billing_period': 'one_time',
      'effective_price_usd': 490,
      'base_price_usd': 490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'data-migration-system-modernization',
      'service_name': 'Data Migration & System Modernization',
      'service_group': 'technology',
      'tagline':
          'Move off spreadsheets and legacy tools without losing the records your business runs on.',
      'price_label': 'From \$1490',
      'billing_period': 'one_time',
      'effective_price_usd': 1490,
      'base_price_usd': 1490,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'custom-api-development',
      'service_name': 'Custom API Development & Developer Portals',
      'service_group': 'technology',
      'tagline':
          'APIs your partners and products can build on — documented, versioned, secured.',
      'price_label': 'From \$1290',
      'billing_period': 'one_time',
      'effective_price_usd': 1290,
      'base_price_usd': 1290,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'iot-smart-business-systems',
      'service_name': 'IoT & Smart Business Systems',
      'service_group': 'technology',
      'tagline':
          'Sensors and connected devices reporting into dashboards and alerts you act on.',
      'price_label': 'From \$2990',
      'billing_period': 'one_time',
      'effective_price_usd': 2990,
      'base_price_usd': 2990,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
  const ServiceOffering(
    JsonRecord({
      'service_code': 'privacy-consent-data-protection',
      'service_name': 'Privacy, Consent & Data Protection Setup',
      'service_group': 'technology',
      'tagline':
          'Consent, retention and data-handling configured properly — technical setup, with your legal counsel.',
      'price_label': 'From \$590',
      'billing_period': 'one_time',
      'effective_price_usd': 590,
      'base_price_usd': 590,
      'discount_percent': 0,
      'currency': 'USD',
    }),
  ),
];

final realPlans = const ServicePlans(
  serviceCode: 'website-design-development',
  tiers: [
    ServiceTier({
      'tier_key': 'basic',
      'name': 'Basic',
      'tier_tagline': 'Essential scope to launch correctly',
      'price_usd': 590,
      'billing_period': 'one_time',
      'is_recommended': false,
      'features': [
        'Core service scope',
        'Responsive delivery',
        'Basic SEO setup',
        'Launch checklist',
        'Email support',
      ],
      'service_name': 'Website Design & Development',
    }),
    ServiceTier({
      'tier_key': 'medium',
      'name': 'Medium',
      'tier_tagline': 'More depth, automation and polish',
      'price_usd': 950,
      'billing_period': 'one_time',
      'is_recommended': true,
      'features': [
        'Everything in Basic',
        'Custom theme direction',
        'More pages/sections',
        'Analytics setup',
        'Conversion copy polish',
      ],
      'service_name': 'Website Design & Development',
    }),
    ServiceTier({
      'tier_key': 'premium',
      'name': 'Premium',
      'tier_tagline': 'Advanced scope for growth and operations',
      'price_usd': 1420,
      'billing_period': 'one_time',
      'is_recommended': false,
      'features': [
        'Everything in Medium',
        'Client accounts or booking',
        'Premium visuals',
        'Multilingual-ready',
        'Priority delivery',
      ],
      'service_name': 'Website Design & Development',
    }),
    ServiceTier({
      'tier_key': 'extra',
      'name': 'Extra',
      'tier_tagline': 'Maximum scope, integrations and priority delivery',
      'price_usd': 2130,
      'billing_period': 'one_time',
      'is_recommended': false,
      'features': [
        'Everything in Premium',
        'Custom integrations',
        'Advanced commerce/portal',
        'Generated visual library',
        'Launch + training',
      ],
      'service_name': 'Website Design & Development',
    }),
  ],
  addons: [
    ServiceAddon({
      'addon_key': 'extra-pages',
      'title': 'Extra pages / sections',
      'description': 'Additional designed pages or major sections.',
      'input_type': 'quantity',
      'min_price_usd': 90,
      'category': 'Design',
    }),
    ServiceAddon({
      'addon_key': 'premium-theme',
      'title': 'Premium theme & art direction',
      'description':
          'Custom visual direction, typography and component styling.',
      'input_type': 'toggle',
      'min_price_usd': 190,
      'category': 'Design',
    }),
    ServiceAddon({
      'addon_key': 'template-variants',
      'title': 'Template variants',
      'description':
          'Three selectable layout/template directions before build.',
      'input_type': 'select',
      'min_price_usd': 120,
      'category': 'Design',
    }),
    ServiceAddon({
      'addon_key': 'brand-kit',
      'title': 'Brand kit',
      'description': 'Logo refinement, colors, fonts and usage guide.',
      'input_type': 'toggle',
      'min_price_usd': 190,
      'category': 'Design',
    }),
  ],
  customizationFields: [],
);

const realSupportChannels = SupportChannels({
  'booking_url': '/book',
  'contact_form_url': '/contact?service=support',
  'help_url': '/support',
  'human_support': true,
  'instagram_url': null,
  'note':
      'Channels without a configured official value are shown as unavailable; LeadTend never publishes personal accounts as support channels.',
  'operator':
      'Rheden Bermillo David, doing business as CondaX Information Technology Solutions',
  'privacy_email': 'privacy@condaxits.com',
  'support_email': 'support@condaxits.com',
  'support_hours': 'pending confirmation',
  'support_phone': '+63 920 121 4011',
  'telegram_url': null,
  'whatsapp_url': null,
});

const realLegalVersion = '2026-12-26.3';

final realLegalDocuments = <LegalDocumentSummary>[
  const LegalDocumentSummary({
    'key': 'terms',
    'title': 'Terms of Service',
    'version': '2026-12-26.3',
    'mandatory': true,
    'url': '/legal/terms',
  }),
  const LegalDocumentSummary({
    'key': 'privacy',
    'title': 'Privacy Policy',
    'version': '2026-12-26.3',
    'mandatory': true,
    'url': '/legal/privacy',
  }),
  const LegalDocumentSummary({
    'key': 'cookies',
    'title': 'Cookie Policy',
    'version': '2026-12-26.3',
    'mandatory': false,
    'url': '/legal/cookies',
  }),
  const LegalDocumentSummary({
    'key': 'acceptable-use',
    'title': 'Acceptable Use Policy',
    'version': '2026-12-26.3',
    'mandatory': false,
    'url': '/legal/acceptable-use',
  }),
  const LegalDocumentSummary({
    'key': 'payment-refund',
    'title': 'Payment, Cancellation and Refund Policy',
    'version': '2026-12-26.3',
    'mandatory': false,
    'url': '/legal/payment-refund',
  }),
  const LegalDocumentSummary({
    'key': 'license',
    'title': 'Service Agreement and License Terms',
    'version': '2026-12-26.3',
    'mandatory': true,
    'url': '/legal/license',
  }),
  const LegalDocumentSummary({
    'key': 'service-agreement',
    'title': 'Project Scope of Work and Delivery Agreement',
    'version': '2026-12-26.3',
    'mandatory': false,
    'url': '/legal/service-agreement',
  }),
  const LegalDocumentSummary({
    'key': 'marketing',
    'title': 'Marketing Communications Consent',
    'version': '2026-12-26.3',
    'mandatory': false,
    'url': '/legal/marketing',
  }),
];

const realBookingAvailability = BookingAvailability(
  configured: false,
  slots: [],
  reason: 'Online booking is not configured yet.',
);

/// Verbatim capture of https://leadtend.tech/rss.xml on 2026-12-27
/// (6 published articles, display fields only).
final realArticles = <Article>[
  Article(
    title: 'A Practical Website Checklist for Local Businesses',
    url: 'https://leadtend.tech/articles/local-business-website-checklist',
    description: 'What a local business website needs before design '
        'polish: clear services, contact routes, booking, trust signals, '
        'local pages and measurable next steps.',
    category: 'Websites',
    publishedAt: DateTime.utc(2026, 12, 26),
  ),
  Article(
    title: 'Google Business Profile Basics for Local Search',
    url:
        'https://leadtend.tech/articles/google-business-profile-local-seo-basics',
    description: 'How to keep a Google Business Profile accurate, choose '
        'categories carefully, publish useful services and photos, and '
        'support it with local website pages.',
    category: 'Local SEO',
    publishedAt: DateTime.utc(2026, 12, 26),
  ),
  Article(
    title: 'What to Define Before Building an Online Booking System',
    url: 'https://leadtend.tech/articles/online-booking-system-requirements',
    description: 'Availability, holds, deposits, reminders, '
        'cancellation rules and staff workflows to define before choosing '
        'or building booking software.',
    category: 'Operations',
    publishedAt: DateTime.utc(2026, 12, 26),
  ),
  Article(
    title: 'A Simple CRM Follow-Up Process for Small Teams',
    url: 'https://leadtend.tech/articles/crm-lead-follow-up-process',
    description: 'A practical lead pipeline, ownership rules, follow-up '
        'timing and data hygiene process that helps small teams avoid '
        'losing enquiries.',
    category: 'CRM',
    publishedAt: DateTime.utc(2026, 12, 26),
  ),
  Article(
    title: 'Technical SEO Audit Priorities That Actually Matter',
    url: 'https://leadtend.tech/articles/technical-seo-audit-priorities',
    description: 'Indexation, canonicals, rendering, internal links, '
        'structured data, performance and accessibility checks to '
        'prioritise in a technical SEO audit.',
    category: 'SEO',
    publishedAt: DateTime.utc(2026, 12, 26),
  ),
  Article(
    title: 'Using AI Automation With Human Review',
    url: 'https://leadtend.tech/articles/ai-automation-human-review',
    description: 'Where AI helps with research, scoring and drafts, '
        'where people should stay responsible, and how to protect '
        'customer data and message quality.',
    category: 'AI Automation',
    publishedAt: DateTime.utc(2026, 12, 26),
  ),
];
