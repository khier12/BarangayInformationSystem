<!DOCTYPE html>
<html lang="en">
    <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <meta name="csrf-token" content="{{ csrf_token() }}">
        <meta name="theme-color" content="#276747">
        <link rel="icon" type="image/jpeg" href="{{ asset('images/Logo_kay-anlog.jpg') }}">
        <title>@yield('title', 'Barangay Information System')</title>
        @fonts
        @vite(['resources/css/app.css', 'resources/js/app.js'])
        @stack('styles')
    </head>
    <body class="workspace-page">
        <a class="skip-link" href="#workspace-main">Skip to content</a>
        <!-- Sidebar Navigation -->
        <aside class="workspace-sidebar" id="workspace-navigation" aria-label="Workspace navigation">
            <a href="{{ route('dashboard') }}" class="brand workspace-brand">
                <x-brand-seal />
                <span class="brand-name">Barangay<br> Kay-Anlog<span>INFORMATION SYSTEM</span></span>
            </a>
            <nav class="workspace-nav" aria-label="Main workspace">
                <x-nav-link :href="route('dashboard')" :active="request()->routeIs('dashboard')" icon="layout-dashboard">Overview</x-nav-link>
                <span class="nav-group-label">BARANGAY RECORDS</span>
                <x-nav-link :href="route('residents.index')" :active="request()->routeIs('residents.*')" icon="users-round">Residents</x-nav-link>
                <x-nav-link :href="route('households.index')" :active="request()->routeIs('households.*')" icon="house">Households</x-nav-link>
                <x-nav-link :href="route('officials.index')" :active="request()->routeIs('officials.*')" icon="badge-check">Officials</x-nav-link>
                <span class="nav-group-label">REQUESTS &amp; DOCUMENTS</span>
                <x-nav-link :href="route('service-requests.index')" :active="request()->routeIs('service-requests.*')" icon="inbox">Resident requests</x-nav-link>
                <x-nav-link :href="route('certificates.index')" :active="request()->routeIs('certificates.*')" icon="files">Certificates</x-nav-link>
                <span class="nav-group-label">CASE MANAGEMENT</span>
                <x-nav-link :href="route('incident-reports.index')" :active="request()->routeIs('incident-reports.*')" icon="message-square-warning">Incident reports</x-nav-link>
                <x-nav-link :href="route('blotters.index')" :active="request()->routeIs('blotters.*')" icon="notebook-pen">Blotter records</x-nav-link>
                <span class="nav-group-label">COMMUNITY SAFETY</span>
                <x-nav-link :href="route('advisories.index')" :active="request()->routeIs('advisories.*')" icon="megaphone">Safety &amp; Advisories</x-nav-link>
            </nav>
            <div class="sidebar-bottom">
                <a href="{{ route('home') }}" class="public-site-link" target="_blank" title="View Public Portal">
                    <i data-lucide="globe"></i>
                    <span>Public Portal</span>
                    <i data-lucide="arrow-up-right"></i>
                </a>
                <div class="sidebar-user-card">
                    <a href="{{ route('profile.edit') }}" class="sidebar-profile" aria-label="Manage your profile" @if (request()->routeIs('profile.*')) aria-current="page" @endif>
                        <div class="staff-avatar-wrapper">
                            <span class="staff-avatar" aria-hidden="true"><i data-lucide="user-round"></i></span>
                        </div>
                        <div class="sidebar-user-meta">
                            <strong class="sidebar-user-name">{{ auth()->user()->name }}</strong>
                            <span class="sidebar-user-role">
                                <i data-lucide="badge-check" aria-hidden="true"></i> Barangay staff
                            </span>
                        </div>
                    </a>
                </div>
                <form method="POST" action="{{ route('logout') }}">
                    @csrf
                    <button type="submit" class="sidebar-logout"><i data-lucide="log-out" aria-hidden="true"></i> Log out</button>
                </form>
            </div>
        </aside>
        <div class="sidebar-backdrop" hidden></div>

        <div class="workspace-shell">
            @section('topbar')
            <header class="workspace-mobile-header">
                <button type="button" class="icon-button sidebar-toggle" aria-label="Open sidebar" aria-controls="workspace-navigation" aria-expanded="false">
                    <i data-lucide="panel-left" aria-hidden="true"></i>
                </button>
                <a href="{{ route('dashboard') }}" class="workspace-mobile-brand" aria-label="Barangay Kay-Anlog admin dashboard">
                    <x-brand-seal />
                    <span>Barangay Kay-Anlog</span>
                </a>
            </header>
            @show

            <main class="workspace-main" id="workspace-main" tabindex="-1" style="@yield('main-style')">
                @hasSection('breadcrumb')
                    <nav class="workspace-breadcrumb" aria-label="Breadcrumb">@yield('breadcrumb')</nav>
                @endif
                @if (session('success'))
                    <div class="no-print" role="status" style="background: var(--success-soft); color: var(--accent-hover); border: 1px solid var(--success-line); padding: 12px 18px; border-radius: 6px; margin-bottom: 20px; font-weight: 500;">
                        {{ session('success') }}
                    </div>
                @endif
                @if (session('warning'))
                    <div class="no-print" role="alert" style="background: var(--warning-soft); color: var(--warning); border: 1px solid var(--warning-line); padding: 12px 18px; border-radius: 6px; margin-bottom: 20px; font-weight: 500;">
                        {{ session('warning') }}
                    </div>
                @endif

                @yield('content')
            </main>
        </div>

        @stack('scripts')
        <x-confirm-dialog />
        <x-pickup-pass-dialog />
        <x-chatbot-widget />
    </body>
</html>
